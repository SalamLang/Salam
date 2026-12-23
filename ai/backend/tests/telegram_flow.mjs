import crypto from "node:crypto";

const API = (process.env.API ?? "http://127.0.0.1:18090").replace(/\/$/, "");
const TG = (process.env.TG ?? "http://127.0.0.1:18097").replace(/\/$/, "");
const GUEST_LIMIT = Number(process.env.GUEST_LIMIT ?? 2);
const SPEECH = (process.env.SPEECH ?? "http://127.0.0.1:18088").replace(/\/$/, "");

let passed = 0;
const failures = [];
function check(name, cond, detail) {
  if (cond) {
    passed += 1;
    console.log(`  ok   ${name}`);
  } else {
    failures.push(name);
    console.log(`  FAIL ${name}${detail === undefined ? "" : `: ${typeof detail === "string" ? detail : JSON.stringify(detail).slice(0, 500)}`}`);
  }
}

async function api(method, path, token, body) {
  const headers = {};
  if (token) headers.Authorization = `Bearer ${token}`;
  if (body !== undefined) headers["Content-Type"] = "application/json";
  const res = await fetch(API + path, { method, headers, body: body === undefined ? undefined : JSON.stringify(body) });
  let json = null;
  try {
    json = await res.json();
  } catch {}
  return { res, json };
}

const log = async () => (await fetch(`${TG}/_log`)).json();
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
async function until(fn, ms = 20000) {
  const end = Date.now() + ms;
  while (Date.now() < end) {
    const v = await fn();
    if (v) return v;
    await sleep(200);
  }
  return null;
}
const inject = (update) => fetch(`${TG}/_inject`, { method: "POST", body: JSON.stringify(update) });
const user = (id, extra = {}) => ({ id, is_bot: false, first_name: `User${id}`, username: `u${id}`, language_code: "en", ...extra });
const say = (id, text) => inject({ message: { message_id: 1, from: user(id), chat: { id, type: "private" }, text } });
const press = (id, data) => inject({ callback_query: { id: `cb${Math.random()}`, from: user(id), data, message: { message_id: 1, chat: { id, type: "private" } } } });

const sentTo = (calls, chat) => calls.filter((c) => ["sendMessage", "editMessageText"].includes(c.method) && String(c.args.chat_id) === String(chat));
const textsTo = (calls, chat) => sentTo(calls, chat).map((c) => c.args.text);
const lastText = async (chat, pattern) => {
  const found = await until(async () => {
    const t = textsTo(await log(), chat);
    return t.reverse().find((x) => pattern.test(x));
  });
  return found;
};


const linkUser = async (id, name) => {
  const reg = await api("POST", "/auth/register", null, { name, email: `tg-${id}-${Date.now()}@test.ir`, password: "password123" });
  const token = reg.json?.token;
  const code = await api("POST", "/telegram/code", token);
  const start = /start=link_([0-9a-f]{32})$/.exec(code.json?.url ?? "")?.[1];
  await say(id, `/start link_${start}`);
  await lastText(id, /Choose your language/);
  await press(id, "l:en");
  await until(async () => sentTo(await log(), id).find((c) => c.args.reply_markup?.inline_keyboard?.some((r) => r[0]?.callback_data === `y:${start}`)));
  await press(id, `y:${start}`);
  check(`${name} linked`, !!(await lastText(id, /Connected\. Your Salam account/)));
  return token;
};

async function fileSection() {
  console.log("photos and files");
  const file = (file_id, path, bytes, extra = {}) => fetch(`${TG}/_file`, { method: "POST", body: JSON.stringify({ file_id, path, b64: bytes.toString("base64"), ...extra }) });
  const sha = (bytes) => crypto.createHash("sha256").update(bytes).digest("hex");
  let mid = 20000;
  const send = (id, fields) => inject({ message: { message_id: ++mid, from: user(id), chat: { id, type: "private" }, ...fields } });
  const mark = async () => (await log()).length;
  const sent = (id, from, pattern) => until(async () => textsTo((await log()).slice(from), id).find((t) => pattern.test(t)), 30000);
  const got = (id, from) => until(async () => (await log()).slice(from).find((c) => c.method === "sendDocument" && String(c.args.chat_id) === String(id)), 30000);
  const settled = async (token) => {
    await until(async () => {
      const list = (await api("GET", "/chats", token)).json?.chats ?? [];
      const last = list[0] && (await api("GET", `/chats/${list[0].id}`, token)).json?.messages?.at(-1);
      return last?.status === "done";
    });
    await sleep(1200);
  };
  const jpg = Buffer.concat([Buffer.from([0xff, 0xd8, 0xff, 0xe0]), Buffer.alloc(3000, 0)]);
  const big = crypto.randomBytes(1800000);
  big.fill(0, 1000, 5000);
  const docx = Buffer.concat([Buffer.from("PK\x03\x04"), crypto.randomBytes(5000)]);
  await file("small", "photos/file_1.jpg", Buffer.from("thumb"));
  await file("large", "photos/file_2.jpg", jpg);
  await file("notes", "documents/file_3.txt", Buffer.from("salam from a file\n"));
  await file("big", "documents/file_4.bin", big);
  await file("docx", "documents/file_5.docx", docx);
  await file("huge", "documents/file_6.bin", jpg, { declared: 13000000 });

  const token = await linkUser(6006, "File User");
  let from = await mark();
  await say(6006, 'tool: shell {"command": "printf salam > salam.txt"}');
  await sent(6006, from, /Tool said/);
  await settled(token);
  from = await mark();
  await fetch(`${TG}/_refuse?n=1`);
  await say(6006, 'tool: send_file {"path": "/work/salam.txt", "caption": "بفرمایید"}');
  let doc = null;
  await sent(6006, from, /ok sent salam\.txt \(5 bytes\)/);
  doc = (await log()).slice(from).filter((c) => c.method === "sendDocument").at(-1);
  check("a file from the sandbox arrives in Telegram", doc?.args.document?.filename === "salam.txt" && doc.args.document.sha === sha(Buffer.from("salam")), doc?.args);
  check("the file goes to the right chat with its caption", doc?.args.chat_id === "6006" && doc.args.caption === "بفرمایید", doc?.args);
  check("a rate limited upload is tried again", (await log()).slice(from).filter((c) => c.method === "sendDocument").length === 2);
  await settled(token);

  from = await mark();
  await say(6006, 'tool: send_file {"path": "missing.txt"}');
  check("a missing file is an error for the assistant", !!(await sent(6006, from, /error no such file: missing\.txt/)));
  await settled(token);

  from = await mark();
  await send(6006, { document: { file_id: "notes", file_size: 18, mime_type: "text/plain", file_name: "یادداشت من.txt" }, caption: "read this" });
  check("a text file is read by the assistant", !!(await sent(6006, from, /Saw images \[\] and text \[یادداشت من\.txt\]/)), textsTo((await log()).slice(from), 6006));
  await settled(token);
  const chats = (await api("GET", "/chats", token)).json?.chats ?? [];
  const history = (await api("GET", `/chats/${chats[0]?.id}`, token)).json?.messages ?? [];
  check("the file is in the site history", history.some((m) => m.body === "read this" && m.files?.[0]?.name === "یادداشت من.txt"), history.slice(-2));
  from = await mark();
  await say(6006, 'tool: read_file {"path": "uploads/یادداشت من.txt"}');
  check("the received file is in the sandbox", !!(await sent(6006, from, /salam from a file/)), textsTo((await log()).slice(from), 6006));
  await settled(token);

  from = await mark();
  await send(6006, { document: { file_id: "big", file_size: big.length, mime_type: "application/octet-stream", file_name: "../big.bin" } });
  await sent(6006, from, /Tool said/);
  await settled(token);
  from = await mark();
  await say(6006, 'tool: send_file {"path": "uploads/_big.bin"}');
  doc = await got(6006, from);
  check("a large binary file survives both ways", doc?.args.document?.size === big.length && doc.args.document.sha === sha(big), doc?.args ?? textsTo((await log()).slice(from), 6006));
  await settled(token);

  const token2 = await linkUser(6007, "Photo User");
  from = await mark();
  await send(6007, { photo: [{ file_id: "small", file_size: 5, width: 90, height: 90 }, { file_id: "large", file_size: jpg.length, width: 900, height: 900 }] });
  check("the largest size of a photo reaches the assistant", !!(await sent(6007, from, /Saw images \[photo-\d+\.jpg image\/jpeg\]/)), textsTo((await log()).slice(from), 6007));
  await settled(token2);
  check("a photo without a caption names the chat", (await api("GET", "/chats", token2)).json?.chats?.[0]?.title.startsWith("photo-"));

  from = await mark();
  const group = { media_group_id: "77" };
  await send(6007, { ...group, photo: [{ file_id: "large", file_size: jpg.length }], caption: "compare" });
  await send(6007, { ...group, photo: [{ file_id: "large", file_size: jpg.length }] });
  await send(6007, { ...group, document: { file_id: "docx", file_size: docx.length, file_name: "a.docx" } });
  check("an album is one message", !!(await sent(6007, from, /Saw images \[photo-\d+\.jpg image\/jpeg, photo-\d+\.jpg image\/jpeg\]/)), textsTo((await log()).slice(from), 6007));
  await settled(token2);
  check("nothing in the album was turned away", !textsTo((await log()).slice(from), 6007).some((t) => /not finished|not supported/.test(t)));
  from = await mark();
  await say(6007, 'tool: send_file {"path": "uploads/a.docx"}');
  doc = await got(6007, from);
  check("a file type the assistant cannot read directly is kept in the sandbox", doc?.args.document?.sha === sha(docx), doc?.args);
  await settled(token2);

  from = await mark();
  await send(6007, { audio: { file_id: "docx", file_size: docx.length, file_name: "song.mp3", mime_type: "audio/mpeg" }, caption: "convert this to wav" });
  await sent(6007, from, /Tool said/);
  await settled(token2);
  await send(6007, { media_group_id: "78", audio: { file_id: "docx", file_size: docx.length, file_name: "one.mp3", mime_type: "audio/mpeg" } });
  await send(6007, { media_group_id: "78", audio: { file_id: "docx", file_size: docx.length, file_name: "two.mp3", mime_type: "audio/mpeg" } });
  await sleep(2500);
  await settled(token2);
  await say(6007, 'tool: list_dir {"path": "uploads"}');
  const listed = await sent(6007, from, /two\.mp3/);
  check("audio with a caption and audio albums are kept as files", /song\.mp3/.test(listed ?? "") && /one\.mp3/.test(listed ?? ""), textsTo((await log()).slice(from), 6007));
  check("those files are not transcribed", !textsTo((await log()).slice(from), 6007).some((t) => /I heard|could not be read|not finished/.test(t)));
  await settled(token2);

  from = await mark();
  const before = (await (await fetch(`${TG}/_downloads`)).json()).length;
  await send(6007, { document: { file_id: "huge", file_size: 13000000, file_name: "huge.bin" } });
  check("a file over the limit is refused", !!(await sent(6007, from, /larger than 12 MB/)));
  check("a refused file is not downloaded", (await (await fetch(`${TG}/_downloads`)).json()).length === before);
  from = await mark();
  await send(6007, { document: { file_id: "gone", file_size: 10, file_name: "gone.txt" } });
  check("a file Telegram cannot give out is named", !!(await sent(6007, from, /Fetching the file gone\.txt from Telegram failed/)));
  from = await mark();
  await send(6007, { sticker: { file_id: "s" } });
  check("other kinds of messages are explained", !!(await sent(6007, from, /This kind of message is not supported/)));

  const web = await api("POST", "/chats", token2, { cloud: true });
  const asked = await api("POST", `/chats/${web.json?.id ?? web.json?.chat?.id}/messages`, token2, { text: 'tool: send_file {"path": "a.txt"}' });
  const chat = web.json?.id ?? web.json?.chat?.id;
  const answer = await until(async () => {
    const m = (await api("GET", `/chats/${chat}/messages/${asked.json?.assistant?.id}`, token2)).json;
    return m?.status === "done" ? m : null;
  });
  check("send_file from the site has no Telegram to send to", /only works while the user is writing from Telegram/.test(answer?.body ?? ""), answer ?? asked.json);

  await press(6008, "l:en");
  await sleep(500);
  from = await mark();
  await send(6008, { photo: [{ file_id: "large", file_size: jpg.length }] });
  check("a guest is asked to sign in for files", !!(await sent(6008, from, /To send photos and files, sign up for free or sign in/)));
}

async function voiceSection() {
  console.log("voice messages");
  const mode = async (m) => (await fetch(`${SPEECH}/mode?mode=${m}`)).json();
  const file = (file_id, path, bytes, extra = {}) => fetch(`${TG}/_file`, { method: "POST", body: JSON.stringify({ file_id, path, b64: bytes.toString("base64"), ...extra }) });
  const ogg = Buffer.concat([Buffer.from("OggS"), Buffer.alloc(300, 7)]);
  const mp3 = Buffer.concat([Buffer.from("ID3"), Buffer.alloc(500, 9)]);
  const wav = Buffer.concat([Buffer.from("RIFF\0\0\0\0WAVEfmt "), Buffer.alloc(200, 3)]);
  const mp4 = Buffer.concat([Buffer.alloc(4), Buffer.from("ftypisom"), Buffer.alloc(200, 5)]);
  let mid = 9000;
  const media = (id, field, obj, extra = {}, chat = { id, type: "private" }) => {
    mid += 1;
    return inject({ message: { message_id: mid, from: user(id), chat, [field]: obj, ...extra } });
  };
  const sent = async (chat, from, pattern) =>
    until(async () => (await log()).slice(from).find((c) => ["sendMessage", "editMessageText"].includes(c.method) && String(c.args.chat_id) === String(chat) && pattern.test(c.args.text)), 20000);
  const mark = async () => (await log()).length;
  const downloads = async () => (await fetch(`${TG}/_downloads`)).json();
  const served = async () => (await mode("ok")).served;

  await mode("ok");
  await file("v1", "voice/file_1.oga", ogg);
  await file("a1", "music/file_2.mp3", mp3);
  await file("w1", "documents/file_3.wav", wav);
  await file("n1", "video_notes/file_4.mp4", mp4);
  await file("pdf", "documents/file_5.pdf", Buffer.from("%PDF-1.4 hello"));
  await file("junk", "voice/file_6.oga", Buffer.from("this is plainly not audio at all"));
  await file("evil", "../../etc/passwd", ogg);
  await file("lie", "voice/file_7.oga", Buffer.alloc(400000, 1), { declared: 900 });
  await file("huge", "voice/file_8.oga", ogg, { declared: 400000 });
  await file("broken", "voice/file_9.oga", ogg, { status: 500 });

  const token = await linkUser(7007, "Voice User");

  let from = await mark();
  await media(7007, "voice", { file_id: "v1", file_size: ogg.length, duration: 3 });
  const heard = await sent(7007, from, /^I heard: "hello "world", this is a test"$/);
  check("a voice note is transcribed and shown back", !!heard, textsTo(await log(), 7007).slice(-3));
  check("the transcript is a reply to the voice message", heard?.args.reply_parameters?.message_id === mid, heard?.args);
  check("the transcript is then answered like a typed message", !!(await sent(7007, from, /Echo: hello|Tool said/)));
  const first = (await mode("ok")).last;
  check("the speech service got the exact audio in the bot language", first?.size === ogg.length && first.language === "en" && first.authorized, first);
  check("a voice note was fetched from the file endpoint", (await downloads()).some((d) => d.path === "voice/file_1.oga" && d.tokenOk));
  const typingSeen = (await log()).slice(from).some((c) => c.method === "sendChatAction" && c.args.action === "typing");
  check("typing is shown while the voice message is worked on", typingSeen);

  await until(async () => (await api("GET", "/chats", token)).json?.chats?.length === 1);
  const chats = (await api("GET", "/chats", token)).json?.chats ?? [];
  check("the transcript is the chat title and history entry", chats[0]?.title.startsWith("hello"), chats);

  from = await mark();
  await media(7007, "audio", { file_id: "a1", file_size: mp3.length, duration: 20, title: "Song", performer: "Band", mime_type: "audio/mpeg", file_name: "song.mp3" });
  check("an mp3 audio file is accepted", !!(await sent(7007, from, /^I heard: /)));
  await lastText(7007, /Echo: hello|Tool said/);

  from = await mark();
  await media(7007, "document", { file_id: "w1", file_size: wav.length, mime_type: "audio/x-wav", file_name: "clip.wav" });
  check("an audio document is accepted", !!(await sent(7007, from, /^I heard: /)));
  from = await mark();
  await media(7007, "video_note", { file_id: "n1", file_size: mp4.length, duration: 5, length: 240 });
  check("a video note is accepted", !!(await sent(7007, from, /^I heard: /)));
  await lastText(7007, /Echo: hello|Tool said/);

  from = await mark();
  await media(7007, "document", { file_id: "pdf", file_size: 14, mime_type: "application/pdf", file_name: "a.pdf" });
  check("other documents are not sent to the speech service", !!(await sent(7007, from, /Tool said/)));

  await mode("empty");
  from = await mark();
  await media(7007, "voice", { file_id: "v1", file_size: ogg.length, duration: 3 });
  check("silence gets a clear message", !!(await sent(7007, from, /Nothing could be recognised\. Try again closer/)));
  from = await mark();
  await media(7007, "audio", { file_id: "a1", file_size: mp3.length, duration: 20, mime_type: "audio/mpeg" });
  check("music with no speech says lyrics may be missed", !!(await sent(7007, from, /Only speech is converted into text, so song lyrics may be missed/)));
  check("an empty transcript is not sent to the assistant", !(await log()).slice(from).some((c) => c.method === "sendMessage" && /Echo|Tool said/.test(c.args.text ?? "")));

  await mode("ok");
  from = await mark();
  await media(7007, "voice", { file_id: "v1", file_size: ogg.length, duration: 3 }, { caption: "/fa" });
  await sent(7007, from, /^I heard/);
  check("a caption with a language code picks that language", (await mode("ok")).last.language === "fa");

  await mode("too_long");
  from = await mark();
  await media(7007, "voice", { file_id: "v1", file_size: ogg.length, duration: 3 });
  check("the service saying too long is explained", !!(await sent(7007, from, /longer than 120 seconds/)));
  await mode("ok");

  const sttBefore = await served();
  from = await mark();
  const dlBefore = (await downloads()).length;
  await media(7007, "voice", { file_id: "v1", file_size: ogg.length, duration: 600 });
  check("a voice note over the length limit is refused", !!(await sent(7007, from, /longer than 120 seconds/)));
  await media(7007, "voice", { file_id: "huge", file_size: 400000, duration: 3 });
  check("a file over the size limit is refused", !!(await sent(7007, from, /larger than 292 KB/)));
  await media(7007, "voice", { file_id: "huge", duration: 3 });
  check("a size only known from getFile is refused too", (await until(async () => (await log()).slice(from).filter((c) => /larger than/.test(c.args.text ?? "")).length >= 2)) === true);
  await sleep(300);
  check("refused files are not downloaded and not converted", (await downloads()).length === dlBefore && (await served()) === sttBefore);

  from = await mark();
  await media(7007, "voice", { file_id: "nope", duration: 3 });
  check("a file Telegram cannot give out is explained", !!(await sent(7007, from, /Fetching the file from Telegram failed/)));
  from = await mark();
  await media(7007, "voice", { file_id: "broken", duration: 3 });
  check("a failing download is explained", !!(await sent(7007, from, /Fetching the file from Telegram failed/)));
  from = await mark();
  await media(7007, "voice", { file_id: "evil", duration: 3 });
  await sent(7007, from, /Fetching the file from Telegram failed/);
  check("a path with dots is never requested", !(await downloads()).some((d) => d.path.includes("..")));
  from = await mark();
  await media(7007, "voice", { file_id: "lie", duration: 3 });
  check("a file larger than Telegram declared is cut off", !!(await sent(7007, from, /Fetching the file from Telegram failed/)));
  from = await mark();
  await media(7007, "voice", { file_id: "junk", duration: 3 });
  check("bytes that are not audio are explained", !!(await sent(7007, from, /could not be read/)));
  check("none of those reached the speech service", (await served()) === sttBefore);

  const token2 = await linkUser(9009, "Second Voice");
  check("the second account is separate", token2 !== token);
  await mode("busy");
  from = await mark();
  await media(9009, "voice", { file_id: "v1", file_size: ogg.length, duration: 3 });
  check("a busy service is explained", !!(await sent(9009, from, /busy right now/)));
  await mode("broken");
  from = await mark();
  await media(9009, "voice", { file_id: "v1", file_size: ogg.length, duration: 3 });
  check("a broken service is explained", !!(await sent(9009, from, /not available right now\. Please send your message as text/)));

  await mode("down");
  await sleep(1500);
  from = await mark();
  await media(9009, "voice", { file_id: "v1", file_size: ogg.length, duration: 3 });
  check("with the speech service down the user is told to send text", !!(await sent(9009, from, /Voice messages are not available right now\. Please send your message as text/)));
  check("nothing is fetched while voice is off", !(await log()).slice(from).some((c) => c.method === "getFile"));
  await say(9009, "typed text still works");
  check("typed messages keep working while voice is off", !!(await lastText(9009, /Echo: typed text still works|Tool said/)));
  await mode("ok");
  await sleep(1500);

  from = await mark();
  await media(9009, "voice", { file_id: "v1", file_size: ogg.length, duration: 3 }, {}, { id: -4004, type: "group" });
  await sleep(1200);
  check("voice in a group is ignored like text", !(await log()).slice(from).some((c) => String(c.args.chat_id) === "-4004"));

  for (let n = 0; n < 7; n += 1) {
    from = await mark();
    await media(9009, "voice", { file_id: "v1", file_size: ogg.length, duration: 3 });
    await sent(9009, from, /^I heard/);
    await sleep(500);
  }
  from = await mark();
  await media(9009, "voice", { file_id: "v1", file_size: ogg.length, duration: 3 });
  check("the hourly voice allowance of a linked user ends", !!(await sent(9009, from, /used this hour's voice messages/)));

  await press(8008, "l:fa");
  from = await mark();
  await media(8008, "voice", { file_id: "v1", file_size: ogg.length, duration: 3 });
  check("a guest in Persian is answered in Persian", !!(await sent(8008, from, /^شنیدم: «/)));
  check("the language sent to the service follows the bot language", (await mode("ok")).last.language === "fa");
  await lastText(8008, /Echo:|Tool said/);
  await sleep(500);
  for (const n of [1, 2]) {
    from = await mark();
    await media(8008, "voice", { file_id: "v1", file_size: ogg.length, duration: 3 });
    await sent(8008, from, /^شنیدم/);
    await sleep(800);
  }
  from = await mark();
  await media(8008, "voice", { file_id: "v1", file_size: ogg.length, duration: 3 });
  const guestLimit = await sent(8008, from, /سهم پیام صوتی مهمان/);
  check("guests get a smaller voice allowance with a sign in button", !!guestLimit && !!guestLimit.args.reply_markup?.inline_keyboard?.[0]?.[0]?.url, guestLimit?.args);
}

async function main() {
  const boot = await until(async () => (await log()).some((c) => c.method === "getMe"));
  check("bot starts and asks getMe", !!boot);
  const calls0 = await log();
  check("webhook cleared", calls0.some((c) => c.method === "deleteWebhook"));
  check("commands registered", calls0.some((c) => c.method === "setMyCommands"));

  await say(1001, "/start");
  check("a new user is asked for a language first", !!(await lastText(1001, /Choose your language/)));
  const menu = sentTo(await log(), 1001).find((c) => /Choose your language/.test(c.args.text));
  check("both languages are offered", menu?.args.reply_markup?.inline_keyboard?.[0]?.length === 2, menu?.args.reply_markup);
  await say(1001, "hello before choosing");
  await sleep(600);
  check("nothing is answered before a language is chosen", !textsTo(await log(), 1001).some((t) => /Echo:|Tool said/.test(t)));
  await press(1001, "l:en");
  const welcome = await lastText(1001, /Salam AI assistant/);
  check("the chosen language gets its own command menu", (await log()).some((c) => c.method === "setMyCommands" && c.args.scope?.chat_id === 1001));
  check("guest welcome", !!welcome);
  const welcomeCall = sentTo(await log(), 1001).find((c) => /Salam AI assistant/.test(c.args.text));
  const loginUrl = welcomeCall?.args.reply_markup?.inline_keyboard?.[0]?.[0]?.url ?? "";
  check("welcome has a login button", /\/telegram\?code=[0-9a-f]{32}$/.test(loginUrl), loginUrl);

  await say(1001, "hello bot");
  const answer = await lastText(1001, /Echo:[\s\S]*Guest messages left/);
  check("guest gets an answer", !!answer, textsTo(await log(), 1001));

  await say(1001, "second one");
  await lastText(1001, /Guest messages are used up/);
  await sleep(500);
  await say(1001, "third one");
  const limited = await lastText(1001, /message limit/);
  check("guest limit stops the chat", !!limited);

  const limitCall = sentTo(await log(), 1001).find((c) => /message limit/.test(c.args.text));
  const url = limitCall?.args.reply_markup?.inline_keyboard?.[0]?.[0]?.url ?? loginUrl;
  const code = /code=([0-9a-f]{32})/.exec(url)?.[1] ?? "";
  check("limit message carries a login link", code.length === 32, url);

  const info = await api("GET", `/telegram/link/${code}`);
  check("link info shows the telegram account", info.res.status === 200 && info.json.name === "User1001" && info.json.username === "u1001", info.json);
  const missing = await api("GET", `/telegram/link/${"0".repeat(32)}`);
  check("unknown link is 404", missing.res.status === 404);

  const email = `tg-${Date.now()}@test.ir`;
  const reg = await api("POST", "/auth/register", null, { name: "Tele User", email, password: "password123" });
  const token = reg.json?.token;
  check("account created", !!token);
  const noauth = await api("POST", "/telegram/link", null, { code });
  check("linking needs sign in", noauth.res.status === 401);
  const linked = await api("POST", "/telegram/link", token, { code });
  check("link confirmed", linked.res.status === 200 && linked.json.ok === true, linked.json);
  const again = await api("POST", "/telegram/link", token, { code });
  check("code works once", again.res.status === 404);
  check("telegram told about the link", !!(await lastText(1001, /Connected\. Your Salam account: Tele User/)));

  await say(1001, "remember my history");
  const afterLink = await lastText(1001, /Echo:|Tool said/);
  check("linked user gets an answer", !!afterLink);
  const chats = await until(async () => {
    const r = await api("GET", "/chats", token);
    return r.json?.chats?.length && r.json.chats[0].title === "remember my history" ? r.json.chats : null;
  });
  check("telegram chat is in the account history", chats?.length === 1 && chats[0].title === "remember my history", chats);
  const detail = await until(async () => {
    const r = await api("GET", `/chats/${chats?.[0]?.id}`, token);
    return r.json?.messages?.length === 2 && r.json.messages[1].status === "done" ? r.json : null;
  });
  check("history holds question and answer", !!detail && /Echo:|Tool said/.test(detail.messages[1].body), detail);

  await say(1001, "/chats");
  const listed = await until(async () => sentTo(await log(), 1001).find((c) => c.args.reply_markup?.inline_keyboard?.some((r) => r[0]?.callback_data === `c:${chats[0].id}`)));
  check("/chats lists the chat with a switch button", !!listed);
  await say(1001, "/new");
  await lastText(1001, /fresh chat/);
  await say(1001, "a brand new topic");
  await lastText(1001, /Echo:|Tool said/);
  const two = await until(async () => {
    const r = await api("GET", "/chats", token);
    return r.json?.chats?.length === 2 ? r.json.chats : null;
  });
  check("/new starts a second chat", !!two);
  await say(1001, "/new");
  await lastText(1001, /fresh chat/);
  const beforeFa = (await log()).length;
  let titled = null;
  for (let attempt = 0; attempt < 3 && !titled; attempt++) {
    const sent = (await log()).length;
    await say(1001, "این یک پیام فارسی بسیار بلند برای آزمایش عنوان گفت‌وگو در فهرست است");
    await until(async () => sentTo((await log()).slice(sent), 1001).find((c) => /Echo:|Tool said|not finished|not available/.test(c.args.text ?? "")), 60000);
    titled = await until(async () => (await api("GET", "/chats", token)).json?.chats?.some((c) => c.title.startsWith("این یک پیام")));
  }
  await sleep(1500);
  const before = (await log()).length;
  await say(1001, "/chats");
  const persian = await until(async () => (await log()).slice(before).find((c) => c.args.reply_markup?.inline_keyboard?.some((r) => /این یک پیام/.test(r[0]?.text ?? ""))), 60000);
  check("a long Persian title is cut on a character boundary", !!persian && !JSON.stringify(persian.args.reply_markup).includes("\ufffd"), persian?.args.reply_markup ?? textsTo((await log()).slice(beforeFa), 1001).slice(-6));
  await press(1001, `c:${chats[0].id}`);
  check("switching reopens an old chat", !!(await lastText(1001, /Chat opened: remember my history/)));

  const code2 = await api("POST", "/telegram/code", token);
  const start = /start=link_([0-9a-f]{32})$/.exec(code2.json?.url ?? "")?.[1];
  check("site makes a Telegram link", code2.res.status === 201 && !!start, code2.json);
  await say(2002, `/start link_${start}`);
  check("a link from the site still asks the language", !!(await lastText(2002, /Choose your language/)));
  await press(2002, "l:en");
  const ask = await until(async () => sentTo(await log(), 2002).find((c) => c.args.reply_markup?.inline_keyboard?.some((r) => r[0]?.callback_data === `y:${start}`)));
  check("bot asks before linking from the site", !!ask && /Tele User/.test(ask.args.text), ask?.args.text);
  await press(2002, `y:${start}`);
  check("second Telegram connected", !!(await lastText(2002, /Connected\. Your Salam account/)));
  const status = await api("GET", "/telegram", token);
  check("account lists both Telegram accounts", status.json?.links?.length === 2 && status.json.bot === "MockBot", status.json);
  const removed = await api("DELETE", "/telegram/2002", token);
  check("site disconnects a Telegram", removed.res.status === 200);
  check("bot says it was disconnected", !!(await lastText(2002, /جدا شد/)));
  const status2 = await api("GET", "/telegram", token);
  check("link list shrinks", status2.json?.links?.length === 1);

  await say(1001, "/logout");
  check("logout answers", !!(await lastText(1001, /disconnected from your account/)));
  const status3 = await api("GET", "/telegram", token);
  check("logout removes the link", status3.json?.links?.length === 0);

  await press(3003, "l:en");
  await say(3003, "/stop");
  check("stop with nothing running", !!(await lastText(3003, /No answer is being written/)));
  await say(3003, "/lang");
  check("language toggles", !!(await lastText(3003, /زبان فارسی شد/)));
  await press(5005, "l:en");
  await say(5005, "slow: 8 explain");
  check("a slow answer shows a live status", !!(await until(async () => textsTo(await log(), 5005).find((t) => /^Thinking\.\.\. \(5s\)/.test(t)), 30000)), textsTo(await log(), 5005));
  check("the final answer replaces the status", !!(await lastText(5005, /Echo: slow: 8/)));

  await fileSection();
  await voiceSection();

  console.log(`\n${passed} passed, ${failures.length} failed`);
  if (failures.length) {
    console.log(failures.join("\n"));
    process.exit(1);
  }
}

const only = { files: fileSection, voice: voiceSection }[process.env.SECTION];
const run = only
  ? async () => {
      await only();
      console.log(`\n${passed} passed, ${failures.length} failed`);
      process.exit(failures.length ? 1 : 0);
    }
  : main;

run().catch((e) => {
  console.error(e);
  process.exit(1);
});
