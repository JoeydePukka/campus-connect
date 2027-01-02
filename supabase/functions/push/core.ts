// Web Push with only the Web Crypto API: RFC 8291 (encryption) and RFC 8292
// (sender identification). No Deno or Supabase imports, so it runs in tests.

export type Subscription = { id: string; endpoint: string; p256dh: string; auth: string };
export type Job = {
  setup?: boolean; id?: string; kind: string; lang: string;
  public_key: string; private_key: string; subscriptions: Subscription[];
};

const text = new TextEncoder();
type Bytes = Uint8Array<ArrayBuffer>;

export function encode(bytes: Uint8Array): string {
  return btoa(String.fromCharCode(...bytes)).replaceAll("+", "-").replaceAll("/", "_").replaceAll("=", "");
}
export function decode(value: string): Bytes {
  return Uint8Array.from(atob(value.replaceAll("-", "+").replaceAll("_", "/")), (c) => c.charCodeAt(0));
}
function join(...parts: Uint8Array[]): Bytes {
  const out = new Uint8Array(parts.reduce((n, p) => n + p.length, 0));
  let at = 0;
  for (const p of parts) { out.set(p, at); at += p.length; }
  return out;
}

const ECDH = { name: "ECDH", namedCurve: "P-256" };
const ECDSA = { name: "ECDSA", namedCurve: "P-256" };

/** Public key as browsers expect it, private key as its "d" value. */
export async function newKeys(): Promise<{ publicKey: string; privateKey: string }> {
  const pair = await crypto.subtle.generateKey(ECDSA, true, ["sign", "verify"]);
  return {
    publicKey: encode(new Uint8Array(await crypto.subtle.exportKey("raw", pair.publicKey))),
    privateKey: (await crypto.subtle.exportKey("jwk", pair.privateKey)).d!,
  };
}

export function importPrivate(publicKey: string, d: string, use: "sign" | "deriveBits"): Promise<CryptoKey> {
  const raw = decode(publicKey);
  const jwk = { kty: "EC", crv: "P-256", x: encode(raw.slice(1, 33)), y: encode(raw.slice(33, 65)), d };
  return crypto.subtle.importKey("jwk", jwk, use === "sign" ? ECDSA : ECDH, false, [use]);
}

async function hkdf(salt: Bytes, key: Bytes, info: Uint8Array, length: number): Promise<Bytes> {
  const k = await crypto.subtle.importKey("raw", key, "HKDF", false, ["deriveBits"]);
  return new Uint8Array(await crypto.subtle.deriveBits(
    { name: "HKDF", hash: "SHA-256", salt, info: join(info) }, k, length * 8));
}

/** [fixed] exists for the test vector in RFC 8291. */
export async function encrypt(message: string, to: Pick<Subscription, "p256dh" | "auth">,
  fixed?: { publicKey: string; privateKey: string; salt: string }): Promise<Bytes> {
  let ours: Bytes, key: CryptoKey;
  if (fixed) {
    ours = decode(fixed.publicKey);
    key = await importPrivate(fixed.publicKey, fixed.privateKey, "deriveBits");
  } else {
    const pair = await crypto.subtle.generateKey(ECDH, true, ["deriveBits"]);
    ours = new Uint8Array(await crypto.subtle.exportKey("raw", pair.publicKey));
    key = pair.privateKey;
  }
  const salt = fixed ? decode(fixed.salt) : crypto.getRandomValues(new Uint8Array(16));
  const theirs = decode(to.p256dh);
  const shared = new Uint8Array(await crypto.subtle.deriveBits(
    { name: "ECDH", public: await crypto.subtle.importKey("raw", theirs, ECDH, false, []) }, key, 256));
  const ikm = await hkdf(decode(to.auth), shared, join(text.encode("WebPush: info\0"), theirs, ours), 32);
  const cek = await hkdf(salt, ikm, text.encode("Content-Encoding: aes128gcm\0"), 16);
  const nonce = await hkdf(salt, ikm, text.encode("Content-Encoding: nonce\0"), 12);
  const aes = await crypto.subtle.importKey("raw", cek, "AES-GCM", false, ["encrypt"]);
  const sealed = await crypto.subtle.encrypt(
    { name: "AES-GCM", iv: nonce }, aes, join(text.encode(message), new Uint8Array([2])));
  return join(salt, new Uint8Array([0, 0, 16, 0, ours.length]), ours, new Uint8Array(sealed));
}

/** Proves to the push service who is sending. Valid for 12 hours. */
export async function authorization(endpoint: string, publicKey: string, privateKey: string,
  contact: string, now = Date.now()): Promise<string> {
  const part = (o: unknown) => encode(text.encode(JSON.stringify(o)));
  const unsigned = part({ typ: "JWT", alg: "ES256" }) + "." +
    part({ aud: new URL(endpoint).origin, exp: Math.floor(now / 1000) + 12 * 3600, sub: contact });
  const signature = await crypto.subtle.sign({ name: "ECDSA", hash: "SHA-256" },
    await importPrivate(publicKey, privateKey, "sign"), text.encode(unsigned));
  return `vapid t=${unsigned}.${encode(new Uint8Array(signature))}, k=${publicKey}`;
}

// A lock screen is seen by others. No names, no content, and nothing that says
// a chat came from an anonymous discussion.
type Topic = "comment" | "reply" | "mention" | "message" | "request" | "accepted" | "post" | "invite";
const TOPIC: Record<string, Topic> = {
  comment: "comment", reply: "reply", message: "message", alias_message: "message",
  friend_request: "request", chat_request: "request", alias_request: "request", alias_close: "request",
  friend_accepted: "accepted", chat_accepted: "accepted", alias_accepted: "accepted", friend_post: "post",
  anonymous_comment: "comment", anonymous_reply: "reply", anonymous_mention: "mention",
  group_invite: "invite", group_comment: "comment", group_reply: "reply",
  group_anonymous_comment: "comment", group_anonymous_reply: "reply",
  group_message: "message", group_anonymous_message: "message",
};
const TEXTS: Record<string, Record<Topic, string>> = {
  "en": { comment: "New comment on your post", reply: "New reply to your comment", mention: "Someone mentioned you", message: "New message",
    request: "New request", accepted: "Your request was accepted", post: "New post from a close friend", invite: "New group invitation" },
  "fr": { comment: "Nouveau commentaire sur votre publication", reply: "Nouvelle réponse à votre commentaire",
    mention: "Quelqu'un vous a mentionné",
    message: "Nouveau message", request: "Nouvelle demande", accepted: "Votre demande a été acceptée",
    post: "Nouvelle publication d'un ami proche", invite: "Nouvelle invitation à un groupe" },
  "ar": { comment: "تعليق جديد على منشورك", reply: "رد جديد على تعليقك", mention: "أشار إليك أحدهم", message: "رسالة جديدة",
    request: "طلب جديد", accepted: "تم قبول طلبك", post: "منشور جديد من صديق مقرّب", invite: "دعوة جديدة إلى مجموعة" },
  "zh-Hans": { comment: "你的帖子有新评论", reply: "你的评论有新回复", mention: "有人提到了你", message: "新消息",
    request: "新请求", accepted: "你的请求已被接受", post: "密友发布了新帖子", invite: "新的群组邀请" },
  "es": { comment: "Nuevo comentario en tu publicación", reply: "Nueva respuesta a tu comentario",
    mention: "Alguien te mencionó",
    message: "Nuevo mensaje", request: "Nueva solicitud", accepted: "Tu solicitud fue aceptada",
    post: "Nueva publicación de un amigo cercano", invite: "Nueva invitación a un grupo" },
  "pt": { comment: "Novo comentário na sua publicação", reply: "Nova resposta ao seu comentário",
    mention: "Alguém mencionou você",
    message: "Nova mensagem", request: "Novo pedido", accepted: "Seu pedido foi aceito",
    post: "Nova publicação de um amigo próximo", invite: "Novo convite para um grupo" },
};

export function notice(kind: string, lang: string): { body: string; tag: Topic; lang: string } | null {
  const topic = TOPIC[kind];
  const known = lang in TEXTS ? lang : "en";
  return topic ? { body: TEXTS[known][topic], tag: topic, lang: known } : null;
}

/** All that a device receives. The id is the notification's own and random: it
 * means nothing without its owner's sign-in. */
export function payload(job: Pick<Job, "id" | "kind" | "lang">): string | null {
  const shown = notice(job.kind, job.lang);
  return shown && JSON.stringify({ ...shown, id: job.id });
}

const HOSTS = /^(fcm\.googleapis\.com|([a-z0-9-]+\.)+push\.apple\.com|([a-z0-9-]+\.)*push\.services\.mozilla\.com|([a-z0-9-]+\.)+notify\.windows\.com)$/;
export function allowed(endpoint: string): boolean {
  try {
    const url = new URL(endpoint);
    return url.protocol === "https:" && url.port === "" && url.username === "" && HOSTS.test(url.hostname);
  } catch {
    return false;
  }
}

/** Sends to every device. [drop] is called for those that no longer exist. */
export async function send(job: Job, contact: string, drop: (id: string) => Promise<void>,
  post: typeof fetch = fetch): Promise<{ sent: number; gone: number; failed: number }> {
  const result = { sent: 0, gone: 0, failed: 0 };
  const message = payload(job);
  if (!message || !job.public_key) return result;
  await Promise.all(job.subscriptions.filter((s) => allowed(s.endpoint)).map(async (s) => {
    try {
      const response = await post(s.endpoint, {
        method: "POST",
        redirect: "error",
        signal: AbortSignal.timeout(15_000),
        headers: {
          "Authorization": await authorization(s.endpoint, job.public_key, job.private_key, contact),
          "Content-Encoding": "aes128gcm", "Content-Type": "application/octet-stream",
          "TTL": "86400", "Urgency": "high",
        },
        body: await encrypt(message, s),
      });
      await response.body?.cancel();
      if (response.ok) result.sent++;
      else if (response.status === 404 || response.status === 410) {
        await drop(s.id);
        result.gone++;
      } else result.failed++;
    } catch {
      result.failed++;
    }
  }));
  return result;
}
