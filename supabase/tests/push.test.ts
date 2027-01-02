import assert from "node:assert/strict";
import { test } from "node:test";
import { allowed, authorization, decode, encode, encrypt, type Job, newKeys, notice, payload, send } from "../functions/push/core.ts";

const phone = {
  p256dh: "BCVxsr7N_eNgVRqvHtD0zTZsEc6-VV-JvLexhqUzORcxaOzi6-AYWXvTBHm4bjyPjs7Vd8pZGH6SRpkNtoIAiw4",
  auth: "BTBZMqHH6r4Tts7J_aSIgg",
};

test("encryption matches the example in RFC 8291", async () => {
  const sealed = await encrypt("When I grow up, I want to be a watermelon", phone, {
    publicKey: "BP4z9KsN6nGRTbVYI_c7VJSPQTBtkgcy27mlmlMoZIIgDll6e3vCYLocInmYWAmS6TlzAC8wEqKK6PBru3jl7A8",
    privateKey: "yfWPiYE-n46HLnH0KqZOF1fJJU3MYrct3AELtAQ-oRw",
    salt: "DGv6ra1nlYgDCS1FRnbzlw",
  });
  assert.equal(encode(sealed), "DGv6ra1nlYgDCS1FRnbzlwAAEABBBP4z9KsN6nGRTbVYI_c7VJSPQTBtkgcy27mlmlMoZIIgDll6e3vCYLocInmYWAmS6TlzAC8wEqKK6PBru3jl7A_yl95bQpu6cVPTpK4Mqgkf1CXztLVBSt2Ks3oZwbuwXPXLWyouBWLVWGNWQexSgSxsj_Qulcy4a-fN");
});

test("the sender signature verifies and names the service", async () => {
  const keys = await newKeys();
  const header = await authorization("https://web.push.apple.com/abc", keys.publicKey, keys.privateKey, "https://example.invalid/");
  const [, token, key] = header.match(/^vapid t=(.+), k=(.+)$/)!;
  assert.equal(key, keys.publicKey);
  const [head, claims, signature] = token.split(".");
  const verifier = await crypto.subtle.importKey("raw", decode(key), { name: "ECDSA", namedCurve: "P-256" }, false, ["verify"]);
  assert.ok(await crypto.subtle.verify({ name: "ECDSA", hash: "SHA-256" }, verifier, decode(signature),
    new TextEncoder().encode(`${head}.${claims}`)));
  const { aud, exp } = JSON.parse(new TextDecoder().decode(decode(claims)));
  assert.equal(aud, "https://web.push.apple.com");
  assert.ok(exp * 1000 > Date.now() && exp * 1000 < Date.now() + 24 * 3600_000);
});

test("texts exist in every language and never mention anonymity", () => {
  const kinds = ["comment", "reply", "friend_request", "friend_accepted", "chat_request", "chat_accepted", "message",
    "friend_post", "alias_request", "alias_accepted", "alias_message", "alias_close", "anonymous_comment", "anonymous_reply",
    "anonymous_mention", "group_invite", "group_comment", "group_reply", "group_anonymous_comment", "group_anonymous_reply"];
  for (const lang of ["en", "fr", "ar", "zh-Hans", "es", "pt"]) {
    for (const kind of kinds) assert.ok(notice(kind, lang)!.body.length > 1, `${lang} ${kind}`);
    assert.deepEqual(notice("alias_message", lang), notice("message", lang));
    assert.deepEqual(notice("alias_request", lang), notice("chat_request", lang));
    assert.deepEqual(notice("anonymous_comment", lang), notice("comment", lang));
    assert.deepEqual(notice("anonymous_reply", lang), notice("reply", lang));
    assert.deepEqual(notice("group_anonymous_comment", lang), notice("group_comment", lang));
    assert.deepEqual(notice("group_anonymous_reply", lang), notice("group_reply", lang));
  }
  assert.equal(notice("message", "xx")!.body, "New message");
  assert.equal(notice("like", "en"), null);
});

test("a device receives the kind of event and the notification's own id, nothing else", () => {
  const id = "00000000-0000-4000-8000-0000000000aa";
  const job = { id, kind: "anonymous_mention", lang: "en", thread_id: "t", alias_no: 3, subscriptions: [], public_key: "k", private_key: "secret" };
  assert.deepEqual(JSON.parse(payload(job)!), { body: "Someone mentioned you", tag: "mention", lang: "en", id });
  assert.equal(payload({ ...job, kind: "like" }), null);
});

test("only browsers' own services are contacted", () => {
  for (const ok of ["https://fcm.googleapis.com/fcm/send/x", "https://web.push.apple.com/x",
    "https://updates.push.services.mozilla.com/wpush/v2/x", "https://wns2-sg2p.notify.windows.com/w/?token=x"]) assert.ok(allowed(ok), ok);
  for (const bad of ["http://fcm.googleapis.com/x", "https://fcm.googleapis.com.example.com/x", "https://localhost/x",
    "https://fcm.googleapis.com:444/x", "https://a@fcm.googleapis.com/x", "nonsense"]) assert.ok(!allowed(bad), bad);
});

test("gone devices are dropped and one failure does not stop the others", async () => {
  const keys = await newKeys();
  const sub = (id: string) => ({ id, endpoint: `https://web.push.apple.com/${id}`, ...phone });
  const job: Job = { kind: "message", lang: "en", public_key: keys.publicKey, private_key: keys.privateKey,
    subscriptions: [sub("ok"), sub("gone"), sub("busy"), sub("down"), { ...sub("evil"), endpoint: "https://example.com/evil" }] };
  const dropped: string[] = [], asked: string[] = [];
  const post = (async (url: string) => {
    const name = url.split("/").pop()!;
    asked.push(name);
    if (name === "down") throw new Error("network");
    return new Response(null, { status: { ok: 201, gone: 410, busy: 429 }[name] });
  }) as unknown as typeof fetch;
  assert.deepEqual(await send(job, "https://example.invalid/", async (id) => { dropped.push(id); }, post),
    { sent: 1, gone: 1, failed: 2 });
  assert.deepEqual(dropped, ["gone"]);
  assert.ok(!asked.includes("evil"));
});
