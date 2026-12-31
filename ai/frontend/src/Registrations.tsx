import { Fragment, useEffect, useState } from "react";
import { api, ApiError, PAGE_SIZE, type Registration, type RegistrationFilters, type RegistrationList } from "./api";
import { Tile } from "./Admin";
import { Select } from "./Select";
import { SearchField } from "./SearchField";
import { IconDownload } from "./icons";
import { fmtDateTime, fmtNum, fmtRelative } from "./format";
import { t } from "./i18n";

function errText(e: unknown, fallback: string): string {
  return e instanceof ApiError ? e.message : fallback;
}

function roleName(role: string): string {
  return role === "teacher" ? t("مدرس", "Teacher") : t("دانش‌آموز", "Student");
}

function levelName(level: string): string {
  if (level === "none") return t("ندارد", "None");
  if (level === "under1") return t("کمتر از ۱ سال", "Under 1 year");
  if (level === "1to3") return t("۱ تا ۳ سال", "1 to 3 years");
  if (level === "3to5") return t("۳ تا ۵ سال", "3 to 5 years");
  if (level === "over5") return t("بیش از ۵ سال", "Over 5 years");
  return level || "-";
}

const SOURCES = ["friend", "internet", "social", "kashan_park"];

function sourceName(source: string): string {
  if (source === "friend") return t("دوست", "A friend");
  if (source === "internet") return t("اینترنت", "Internet");
  if (source === "social") return t("شبکه‌های اجتماعی", "Social media");
  if (source === "kashan_park") return t("پارک علم و فناوری دانشگاه کاشان", "University of Kashan Science and Technology Park");
  return source || t("پاسخ داده نشده", "Not answered");
}

function groupName(group: string, key: string): string {
  if (group === "heard_from") return sourceName(key);
  if (group === "coding_experience") return levelName(key);
  if (group === "teaching_experience") return key ? levelName(key) : t("دانش‌آموزان (بدون پاسخ)", "Students (not asked)");
  if (group === "lang") return key === "en" ? "English" : "فارسی";
  return key || "-";
}

function deviceKind(kind: string): string {
  if (kind === "mobile" || kind === "phone") return t("گوشی", "Phone");
  if (kind === "tablet") return t("تبلت", "Tablet");
  if (kind === "desktop") return t("رایانه", "Computer");
  if (kind === "tv") return t("تلویزیون", "TV");
  if (kind === "bot") return t("ربات", "Bot");
  return kind || "-";
}

function pad(n: number): string {
  return String(n).padStart(2, "0");
}

function birthDate(r: Registration): string {
  const date = r.birth_month > 0 ? `${r.birth_year}/${pad(r.birth_month)}/${pad(r.birth_day)}` : String(r.birth_year);
  return `${date} (${r.calendar === "jalali" ? t("شمسی", "Solar Hijri") : t("میلادی", "Gregorian")})`;
}

function age(r: Registration): number {
  return new Date().getFullYear() - r.birth_year_gregorian;
}

function deviceLine(r: Registration): string {
  return [r.os_label, r.browser_label].filter(Boolean).join(" · ") || "-";
}

const CSV_COLUMNS: { title: () => string; value: (r: Registration) => string }[] = [
  { title: () => t("شماره", "ID"), value: (r) => String(r.id) },
  { title: () => t("زمان ثبت‌نام", "Registered at"), value: (r) => new Date(r.created * 1000).toISOString() },
  { title: () => t("نقش", "Role"), value: (r) => roleName(r.role) },
  { title: () => t("نام", "First name"), value: (r) => r.first_name },
  { title: () => t("نام خانوادگی", "Last name"), value: (r) => r.last_name },
  { title: () => t("موبایل", "Mobile"), value: (r) => r.mobile },
  { title: () => t("ایمیل", "Email"), value: (r) => r.email },
  { title: () => t("استان", "Province"), value: (r) => r.province },
  { title: () => t("شهر", "City"), value: (r) => r.city },
  { title: () => t("تاریخ تولد", "Birth date"), value: birthDate },
  { title: () => t("سال تولد میلادی", "Gregorian birth year"), value: (r) => String(r.birth_year_gregorian) },
  { title: () => t("تجربه‌ی برنامه‌نویسی", "Coding experience"), value: (r) => levelName(r.coding_experience) },
  { title: () => t("تجربه‌ی تدریس", "Teaching experience"), value: (r) => (r.teaching_experience ? levelName(r.teaching_experience) : "") },
  { title: () => t("معرفی", "Introduction"), value: (r) => r.intro },
  { title: () => t("معرف", "Heard from"), value: (r) => (r.heard_from ? sourceName(r.heard_from) : "") },
  { title: () => t("زبان فرم", "Form language"), value: (r) => r.lang },
  { title: () => t("نوع دستگاه", "Device type"), value: (r) => deviceKind(r.device_kind) },
  { title: () => t("مدل دستگاه", "Device model"), value: (r) => r.device_model },
  { title: () => t("سیستم‌عامل", "Operating system"), value: (r) => r.os_label },
  { title: () => t("مرورگر", "Browser"), value: (r) => r.browser_label },
  { title: () => t("موتور مرورگر", "Engine"), value: (r) => r.engine },
  { title: () => t("معماری", "Architecture"), value: (r) => r.arch },
  { title: () => t("اندازه‌ی صفحه", "Screen"), value: (r) => r.client.screen ?? "" },
  { title: () => t("اندازه‌ی پنجره", "Window"), value: (r) => r.client.viewport ?? "" },
  { title: () => t("تراکم پیکسل", "Pixel ratio"), value: (r) => r.client.pixel_ratio ?? "" },
  { title: () => t("زبان‌های مرورگر", "Browser languages"), value: (r) => r.client.languages || r.accept_language },
  { title: () => t("منطقه‌ی زمانی", "Time zone"), value: (r) => r.client.timezone ?? "" },
  { title: () => t("پلتفرم", "Platform"), value: (r) => r.client.platform ?? "" },
  { title: () => t("هسته‌های پردازنده", "Processor cores"), value: (r) => r.client.cores ?? "" },
  { title: () => t("حافظه (گیگابایت)", "Memory (GB)"), value: (r) => r.client.memory ?? "" },
  { title: () => t("نقاط لمس", "Touch points"), value: (r) => r.client.touch_points ?? "" },
  { title: () => t("صفحه‌ی ارجاع‌دهنده", "Referrer"), value: (r) => r.client.referrer ?? "" },
  { title: () => "IP", value: (r) => r.ip },
  { title: () => "User-Agent", value: (r) => r.agent },
];

function csvCell(text: string): string {
  const safe = /^[=+\-@\t\r]/.test(text) ? `'${text}` : text;
  return `"${safe.replace(/"/g, '""')}"`;
}

function toCsv(rows: Registration[]): string {
  const head = CSV_COLUMNS.map((c) => csvCell(c.title())).join(",");
  const body = rows.map((r) => CSV_COLUMNS.map((c, i) => (i === 5 && /^\d+$/.test(r.mobile) ? `="${r.mobile}"` : csvCell(c.value(r)))).join(","));
  return `﻿${[head, ...body].join("\r\n")}\r\n`;
}

function save(name: string, text: string) {
  const url = URL.createObjectURL(new Blob([text], { type: "text/csv;charset=utf-8" }));
  const a = document.createElement("a");
  a.href = url;
  a.download = name;
  document.body.appendChild(a);
  a.click();
  a.remove();
  window.setTimeout(() => URL.revokeObjectURL(url), 1000);
}

function Fact({ label, value, ltr, wide }: { label: string; value: string; ltr?: boolean; wide?: boolean }) {
  if (!value) return null;
  return (
    <div className={`reg-fact${wide ? " wide" : ""}`}>
      <dt>{label}</dt>
      <dd dir={ltr ? "ltr" : "auto"}>{value}</dd>
    </div>
  );
}

function Details({ r }: { r: Registration }) {
  return (
    <div className="reg-details">
      <h4>{t("مشخصات", "Person")}</h4>
      <dl>
        <Fact label={t("تاریخ تولد", "Birth date")} value={birthDate(r)} />
        <Fact label={t("ایمیل", "Email")} value={r.email} ltr />
        <Fact label={t("تجربه‌ی برنامه‌نویسی", "Coding experience")} value={levelName(r.coding_experience)} />
        <Fact label={t("تجربه‌ی تدریس", "Teaching experience")} value={r.teaching_experience ? levelName(r.teaching_experience) : ""} />
        <Fact label={t("معرف", "Heard from")} value={r.heard_from ? sourceName(r.heard_from) : ""} />
        <Fact label={t("زبان فرم", "Form language")} value={r.lang === "en" ? "English" : "فارسی"} />
        <Fact label={t("زمان ثبت‌نام", "Registered at")} value={fmtDateTime(r.created)} />
        <Fact label={t("معرفی", "Introduction")} value={r.intro} wide />
      </dl>
      <h4>{t("دستگاه و مرورگر", "Device and browser")}</h4>
      <dl>
        <Fact label={t("نوع دستگاه", "Device type")} value={r.device_kind ? deviceKind(r.device_kind) : ""} />
        <Fact label={t("مدل", "Model")} value={r.device_model} ltr />
        <Fact label={t("سیستم‌عامل", "Operating system")} value={r.os_label} ltr />
        <Fact label={t("مرورگر", "Browser")} value={r.browser_label} ltr />
        <Fact label={t("موتور مرورگر", "Engine")} value={r.engine} ltr />
        <Fact label={t("معماری", "Architecture")} value={r.arch} ltr />
        <Fact label={t("پلتفرم", "Platform")} value={r.client.platform ?? ""} ltr />
        <Fact label={t("اندازه‌ی صفحه", "Screen")} value={r.client.screen ?? ""} ltr />
        <Fact label={t("اندازه‌ی پنجره", "Window")} value={r.client.viewport ?? ""} ltr />
        <Fact label={t("تراکم پیکسل", "Pixel ratio")} value={r.client.pixel_ratio ?? ""} ltr />
        <Fact label={t("نقاط لمس", "Touch points")} value={r.client.touch_points ?? ""} ltr />
        <Fact label={t("هسته‌های پردازنده", "Processor cores")} value={r.client.cores ?? ""} ltr />
        <Fact label={t("حافظه (گیگابایت)", "Memory (GB)")} value={r.client.memory ?? ""} ltr />
        <Fact label={t("منطقه‌ی زمانی", "Time zone")} value={r.client.timezone ?? ""} ltr />
        <Fact label={t("زبان‌های مرورگر", "Browser languages")} value={r.client.languages || r.accept_language} ltr />
        <Fact label={t("صفحه‌ی ارجاع‌دهنده", "Referrer")} value={r.client.referrer ?? ""} ltr wide />
        <Fact label="IP" value={r.ip} ltr />
        <Fact label="User-Agent" value={r.agent} ltr wide />
      </dl>
    </div>
  );
}

export function Registrations({ notify }: { notify: (msg: string, ok?: boolean) => void }) {
  const [role, setRole] = useState("");
  const [province, setProvince] = useState("");
  const [heard, setHeard] = useState("");
  const [group, setGroup] = useState("heard_from");
  const [q, setQ] = useState("");
  const [query, setQuery] = useState("");
  const [offset, setOffset] = useState(0);
  const [data, setData] = useState<RegistrationList | null>(null);
  const [open, setOpen] = useState<number | null>(null);
  const [loading, setLoading] = useState(false);
  const [exporting, setExporting] = useState(false);
  const [error, setError] = useState("");
  const [round, setRound] = useState(0);
  const filters: RegistrationFilters = { role, province, heard, group, q: query };

  useEffect(() => {
    const timer = window.setTimeout(() => {
      setQuery(q.trim());
      setOffset(0);
    }, 350);
    return () => window.clearTimeout(timer);
  }, [q]);

  useEffect(() => {
    let live = true;
    setLoading(true);
    setError("");
    api
      .adminRegistrations({ role, province, heard, group, q: query }, offset)
      .then((r) => live && setData(r))
      .catch((e) => live && setError(errText(e, t("بارگذاری ثبت‌نام‌ها ناموفق بود.", "Could not load the sign-ups."))))
      .finally(() => live && setLoading(false));
    return () => {
      live = false;
    };
  }, [role, province, heard, group, query, offset, round]);

  const exportCsv = async () => {
    setExporting(true);
    try {
      const r = await api.adminRegistrations(filters, 0, true);
      save(`salam-registrations-${new Date().toISOString().slice(0, 10)}.csv`, toCsv(r.registrations));
      notify(t(`${fmtNum(r.registrations.length)} ردیف دانلود شد.`, `${fmtNum(r.registrations.length)} rows downloaded.`), true);
    } catch (e) {
      notify(errText(e, t("خروجی گرفتن ناموفق بود.", "The export failed.")), false);
    } finally {
      setExporting(false);
    }
  };

  const rows = data?.registrations ?? [];
  const total = data?.total ?? 0;
  const roles = [
    { value: "", label: t("همه‌ی نقش‌ها", "All roles") },
    { value: "student", label: t("دانش‌آموز", "Students") },
    { value: "teacher", label: t("مدرس", "Teachers") },
  ];
  const provinces = [{ value: "", label: t("همه‌ی استان‌ها", "All provinces") }, ...(data?.provinces ?? []).map((p) => ({ value: p.name, label: `${p.name} (${fmtNum(p.count)})` }))];

  const sources = [{ value: "", label: t("همه‌ی معرف‌ها", "All sources") }, ...SOURCES.map((s) => ({ value: s, label: sourceName(s) })), { value: "none", label: sourceName("") }];
  const groupOptions = [
    { value: "heard_from", label: t("معرف", "Source") },
    { value: "province", label: t("استان", "Province") },
    { value: "city", label: t("شهر", "City") },
    { value: "coding_experience", label: t("تجربه‌ی برنامه‌نویسی", "Coding experience") },
    { value: "teaching_experience", label: t("تجربه‌ی تدریس", "Teaching experience") },
    { value: "lang", label: t("زبان فرم", "Form language") },
  ];
  const groups = data?.groups ?? [];
  const sum = groups.reduce((a, g) => ({ students: a.students + g.students, teachers: a.teachers + g.teachers, total: a.total + g.total }), { students: 0, teachers: 0, total: 0 });
  const pickGroup = group === "heard_from" ? (key: string) => setHeard(key || "none") : group === "province" ? (key: string) => setProvince(key) : null;

  return (
    <>
      {data && (
        <div className="tiles tiles-4">
          <Tile label={t("همه‌ی ثبت‌نام‌ها", "All sign-ups")} value={data.stats.all} />
          <Tile label={t("دانش‌آموزان", "Students")} value={data.stats.students} />
          <Tile label={t("مدرس‌ها", "Teachers")} value={data.stats.teachers} />
          <Tile label={t("۷ روز اخیر", "Last 7 days")} value={data.stats.week} />
        </div>
      )}
      {data && (
        <section className="card panel">
          <div className="panel-head">
            <h3>{t("تعداد در هر گروه", "Counts by group")}</h3>
            <div className="reg-tools">
              <Select value={group} options={groupOptions} ariaLabel={t("گروه‌بندی بر اساس", "Group by")} onChange={setGroup} />
            </div>
          </div>
          <div className={`table-wrap ${loading ? "busy" : ""}`}>
            <table className="data-table">
              <thead>
                <tr>
                  <th scope="col">{groupOptions.find((o) => o.value === group)?.label}</th>
                  <th scope="col">{t("دانش‌آموز", "Students")}</th>
                  <th scope="col">{t("مدرس", "Teachers")}</th>
                  <th scope="col">{t("جمع", "Total")}</th>
                  <th scope="col">{t("سهم", "Share")}</th>
                </tr>
              </thead>
              <tbody>
                {groups.map((g) => (
                  <tr key={g.key}>
                    <td>
                      {pickGroup ? (
                        <button
                          type="button"
                          className="link"
                          onClick={() => {
                            pickGroup(g.key);
                            setOffset(0);
                          }}
                        >
                          <bdi>{groupName(group, g.key)}</bdi>
                        </button>
                      ) : (
                        <bdi>{groupName(group, g.key)}</bdi>
                      )}
                    </td>
                    <td>{fmtNum(g.students)}</td>
                    <td>{fmtNum(g.teachers)}</td>
                    <td>{fmtNum(g.total)}</td>
                    <td>
                      {fmtNum(Math.round((g.total * 100) / Math.max(1, sum.total)))}
                      {t("٪", "%")}
                    </td>
                  </tr>
                ))}
                {groups.length === 0 ? (
                  <tr>
                    <td colSpan={5} className="empty-cell">
                      {t("ثبت‌نامی با این فیلتر پیدا نشد.", "No sign-up matches these filters.")}
                    </td>
                  </tr>
                ) : (
                  <tr>
                    <td>
                      <strong>{t("جمع کل", "All groups")}</strong>
                    </td>
                    <td>{fmtNum(sum.students)}</td>
                    <td>{fmtNum(sum.teachers)}</td>
                    <td>{fmtNum(sum.total)}</td>
                    <td />
                  </tr>
                )}
              </tbody>
            </table>
          </div>
        </section>
      )}
      <section className="card panel">
        <div className="panel-head">
          <h3>{t("ثبت‌نام‌های آموزش", "Course sign-ups")}</h3>
          <div className="reg-tools">
            <button type="button" className="button ghost small" disabled={loading} onClick={() => setRound((n) => n + 1)}>
              {t("تازه‌سازی", "Refresh")}
            </button>
            <button type="button" className="button small" disabled={exporting || total === 0} onClick={exportCsv}>
              <IconDownload width={15} height={15} aria-hidden="true" />
              {t("خروجی CSV", "Export CSV")}
            </button>
          </div>
        </div>
        <div className="reg-filters">
          <SearchField value={q} onChange={setQ} placeholder={t("جست‌وجوی نام، موبایل، ایمیل یا شهر", "Search name, mobile, email or city")} />
          <Select
            value={role}
            options={roles}
            ariaLabel={t("نقش", "Role")}
            onChange={(v) => {
              setRole(v);
              setOffset(0);
            }}
          />
          <Select
            value={heard}
            options={sources}
            ariaLabel={t("معرف", "Heard from")}
            onChange={(v) => {
              setHeard(v);
              setOffset(0);
            }}
          />
          <Select
            value={province}
            options={provinces}
            searchable
            searchLabel={t("جست‌وجوی استان", "Search provinces")}
            ariaLabel={t("استان", "Province")}
            onChange={(v) => {
              setProvince(v);
              setOffset(0);
            }}
          />
        </div>
        {error && (
          <div className="form-error" role="alert">
            {error}
          </div>
        )}
        {data === null && !error ? (
          <div className="list-loading" role="status">
            <span className="spinner" />
          </div>
        ) : (
          <>
            <div className={`table-wrap ${loading ? "busy" : ""}`}>
              <table className="data-table reg-table">
                <thead>
                  <tr>
                    <th scope="col">{t("نام", "Name")}</th>
                    <th scope="col">{t("نقش", "Role")}</th>
                    <th scope="col">{t("موبایل", "Mobile")}</th>
                    <th scope="col">{t("استان و شهر", "Province and city")}</th>
                    <th scope="col">{t("سن", "Age")}</th>
                    <th scope="col">{t("برنامه‌نویسی", "Coding")}</th>
                    <th scope="col">{t("دستگاه", "Device")}</th>
                    <th scope="col">{t("زمان", "When")}</th>
                  </tr>
                </thead>
                <tbody>
                  {rows.map((r) => (
                    <Fragment key={r.id}>
                      <tr className={open === r.id ? "selected" : ""}>
                        <td>
                          <button type="button" className="link" onClick={() => setOpen((o) => (o === r.id ? null : r.id))} aria-expanded={open === r.id}>
                            <bdi>
                              {r.first_name} {r.last_name}
                            </bdi>
                          </button>
                        </td>
                        <td>{roleName(r.role)}</td>
                        <td dir="ltr" className="cell-ltr">
                          <a href={`tel:${r.mobile}`}>{r.mobile}</a>
                        </td>
                        <td>
                          <bdi>
                            {r.province}، {r.city}
                          </bdi>
                        </td>
                        <td>{fmtNum(age(r))}</td>
                        <td>{levelName(r.coding_experience)}</td>
                        <td dir="ltr" className="cell-ltr">
                          {deviceLine(r)}
                        </td>
                        <td title={fmtDateTime(r.created)}>{fmtRelative(r.created)}</td>
                      </tr>
                      {open === r.id && (
                        <tr>
                          <td colSpan={8} className="reg-open">
                            <Details r={r} />
                          </td>
                        </tr>
                      )}
                    </Fragment>
                  ))}
                  {rows.length === 0 && !loading && (
                    <tr>
                      <td colSpan={8} className="empty-cell">
                        {role || province || heard || query ? t("ثبت‌نامی با این فیلتر پیدا نشد.", "No sign-up matches these filters.") : t("هنوز کسی ثبت‌نام نکرده است.", "Nobody has signed up yet.")}
                      </td>
                    </tr>
                  )}
                </tbody>
              </table>
            </div>
            <div className="pager">
              <span className="muted">
                {fmtNum(total === 0 ? 0 : offset + 1)} {t("تا", "to")} {fmtNum(Math.min(total, offset + rows.length))} {t("از", "of")} {fmtNum(total)}
              </span>
              <div>
                <button type="button" className="button ghost small" disabled={offset === 0 || loading} onClick={() => setOffset(Math.max(0, offset - PAGE_SIZE))}>
                  {t("قبلی", "Previous")}
                </button>
                <button type="button" className="button ghost small" disabled={offset + PAGE_SIZE >= total || loading} onClick={() => setOffset(offset + PAGE_SIZE)}>
                  {t("بعدی", "Next")}
                </button>
              </div>
            </div>
          </>
        )}
      </section>
    </>
  );
}
