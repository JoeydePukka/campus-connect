// Two students acting at the same moment. Needs a full Postgres with psql and an
// empty database named in RACE_DATABASE, as in the quality checks; otherwise
// skipped, because embedded Postgres has only one connection.
import assert from "node:assert/strict";
import { spawn, type ChildProcessWithoutNullStreams } from "node:child_process";
import { test } from "node:test";
import { migrations, supabase } from "./setup.ts";

const database = process.env.RACE_DATABASE;
const [author, reader] = [1, 2].map((n) => `00000000-0000-4000-8000-00000000000${n}`);

class Session {
  private psql: ChildProcessWithoutNullStreams = spawn("psql", ["-XAtq", "-d", database!]);
  private output = "";
  private errors = "";
  private marks = 0;
  private changed = () => {};

  constructor() {
    this.psql.stdout.on("data", (d) => { this.output += d; this.changed(); });
    this.psql.stderr.on("data", (d) => { this.errors += d; });
    this.psql.on("exit", () => this.changed());
  }

  // The rows as text, and the SQLSTATE of the last statement.
  async run(sql: string): Promise<{ rows: string; state: string }> {
    const mark = `mark${++this.marks}:`;
    this.psql.stdin.write(`${sql}\n;\n\\echo ${mark} :LAST_ERROR_SQLSTATE :ERROR\n`);
    for (;;) {
      const found = this.output.match(new RegExp(`^([^]*?)^${mark} (\\S+) (\\S+)\\n`, "m"));
      if (found) {
        this.output = this.output.slice(found[0].length);
        return { rows: found[1].trim(), state: found[3] === "true" ? found[2] : "ok" };
      }
      if (this.psql.exitCode !== null) throw new Error(`psql ended: ${this.errors}`);
      await new Promise<void>((resolve) => { this.changed = resolve; });
    }
  }
  async ok(sql: string): Promise<string> {
    const { rows, state } = await this.run(sql);
    assert.equal(state, "ok", `${sql.slice(0, 200)}\n${this.errors}`);
    return rows;
  }
  become(user: string) {
    return this.ok(`select set_config('request.jwt.claim.sub', '${user}', false)`)
      .then(() => this.ok("set role authenticated"));
  }
  close() { this.psql.stdin.end(); }
}

test("reporting and deleting at the same moment", { skip: database ? false : "no RACE_DATABASE", timeout: 60_000 }, async (t) => {
  const [server, one, two] = [new Session(), new Session(), new Session()];
  t.after(() => [server, one, two].forEach((s) => s.close()));
  await server.ok(supabase);
  for (const sql of migrations) await server.ok(sql);
  await server.ok(`insert into auth.users values ('${author}', '{"display_name":"Ann","preferred_language":"en"}'),
    ('${reader}', '{"display_name":"Bo","preferred_language":"en"}')`);
  const pids = new Map<Session, string>();
  for (const s of [one, two]) pids.set(s, await s.ok("select pg_backend_pid()"));
  await one.become(author);
  await two.become(reader);

  const waiting = async (s: Session) => {
    for (let i = 0; i < 100; i++) {
      if (await server.ok(`select cardinality(pg_blocking_pids(${pids.get(s)}))`) !== "0") return;
      await new Promise((resolve) => setTimeout(resolve, 50));
    }
    assert.fail("the second student was not made to wait");
  };
  const create = async (type: string) => {
    const post = () => one.ok("select create_post('p')");
    const thread = () => one.ok("select create_anonymous_thread('t')");
    if (type === "post") return post();
    if (type === "comment") return one.ok(`select add_comment('${await post()}', 'c')`);
    if (type === "anonymous_thread") return thread();
    return one.ok(`select add_anonymous_comment('${await thread()}', 'c')`);
  };
  const remove = (type: string, id: string) => `select delete_content('${type}', '${id}')`;
  const report = (type: string, id: string) =>
    `insert into reports (content_type, content_id, reason) values ('${type}', '${id}', 'spam')`;
  const reports = (id: string) => server.ok(`select count(*) from public.reports where content_id = '${id}'`);

  for (const type of ["post", "comment", "anonymous_thread", "anonymous_comment"]) {
    await t.test(`${type}: a deletion that comes first leaves nothing to report`, async () => {
      const id = await create(type);
      await one.ok("begin");
      await one.ok(remove(type, id));
      const second = two.run(report(type, id));
      await waiting(two);
      await one.ok("commit");
      assert.equal((await second).state, "23503");
      assert.equal(await reports(id), "0");
    });
    await t.test(`${type}: a report that comes first stops the deletion`, async () => {
      const id = await create(type);
      await two.ok("begin");
      await two.ok(report(type, id));
      const second = one.run(remove(type, id));
      await waiting(one);
      await two.ok("commit");
      assert.equal((await second).state, "P0423");
      assert.equal(await reports(id), "1");
    });
  }

  await t.test("two first anonymous posts in a group get different aliases", async () => {
    // Every draw gives the same name until someone has taken it.
    await server.ok(`create sequence private.draws;
      create or replace function private.random_alias() returns text language sql volatile as
      $$ select 'Otter ' || (1000 + greatest(nextval('private.draws') - 2, 0)) $$`);
    const group = await one.ok("select create_group('Race', '', false)");
    await two.ok(`select join_group('${group}')`);
    await one.ok("begin");
    await one.ok(`select add_group_post('${group}', true, 'first')`);
    const second = two.run(`select add_group_post('${group}', true, 'second')`);
    await waiting(two);
    await one.ok("commit");
    assert.equal((await second).state, "ok");
    assert.equal(await server.ok("select string_agg(alias, ',' order by alias) from private.group_aliases"), "Otter 1000,Otter 1001");
  });

  await t.test("group chat: two messages at once take turns, and each has its own alias", async () => {
    const group = await one.ok("select create_group('Chat race', '', false)");
    await two.ok(`select join_group('${group}')`);
    await one.ok("begin");
    const first = await one.ok(`select send_group_message('${group}', true, 'first')`);
    const second = two.run(`select send_group_message('${group}', true, 'second')`);
    await waiting(two);
    await one.ok("commit");
    assert.equal((await second).state, "ok");
    assert.equal(await server.ok(`select string_agg(body, ',' order by created_at) || count(distinct alias)
      from private.group_messages where group_id = '${group}'`), "first,second2");
    assert.equal(await server.ok(`select string_agg(distinct changes::text, ',') from public.group_chat_states
      where group_id = '${group}' and anonymous`), "2");

    // Reported first: the author cannot remove it.
    await two.ok("begin");
    await two.ok(report("group_message", first));
    const removal = one.run(`select remove_group_content('group_message', '${first}')`);
    await waiting(one);
    await two.ok("commit");
    // The author owns this group, so it is hidden and kept for review.
    assert.equal((await removal).state, "ok");
    assert.equal(await server.ok(`select removed_at is not null from private.group_messages where id = '${first}'`), "t");
  });

  await t.test("group chat: whoever is being removed cannot write any more", async () => {
    const group = await one.ok("select create_group('Removal race', '', false)");
    await two.ok(`select join_group('${group}')`);
    await one.ok("begin");
    await one.ok(`select remove_group_member('${group}', '${reader}')`);
    const late = two.run(`select send_group_message('${group}', false, 'still here')`);
    await waiting(two);
    await one.ok("commit");
    assert.equal((await late).state, "42501");
  });
});
