import { useEffect, useId, useRef, useState, type FormEvent } from "react";
import { createPortal } from "react-dom";
import { api, ApiError } from "./api";
import { Checkbox } from "./Checkbox";
import { fmtNum } from "./format";
import { IconCheck, IconCopy, IconEye, IconEyeOff, IconKey } from "./icons";
import { t } from "./i18n";

export type PasswordTarget = { id: number; name: string; email: string };

const ALPHABET = "abcdefghjkmnpqrstuvwxyzABCDEFGHJKMNPQRSTUVWXYZ23456789";
const LENGTH = 16;

function generate(): string {
  const limit = 256 - (256 % ALPHABET.length);
  let out = "";
  while (out.length < LENGTH) {
    for (const b of crypto.getRandomValues(new Uint8Array(LENGTH))) {
      if (b < limit && out.length < LENGTH) out += ALPHABET[b % ALPHABET.length];
    }
  }
  return out;
}

type Props = {
  user: PasswordTarget;
  notify: (msg: string, ok?: boolean) => void;
  onClose: () => void;
  onSaved?: () => void;
};

export function PasswordDialog({ user, notify, onClose, onSaved }: Props) {
  const titleId = useId();
  const input = useRef<HTMLInputElement>(null);
  const [password, setPassword] = useState("");
  const [show, setShow] = useState(false);
  const [signOut, setSignOut] = useState(true);
  const [copied, setCopied] = useState(false);
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState("");

  useEffect(() => {
    const previous = document.activeElement as HTMLElement | null;
    const root = document.getElementById("root");
    const overflow = document.body.style.overflow;
    document.body.style.overflow = "hidden";
    root?.setAttribute("inert", "");
    input.current?.focus();
    return () => {
      document.body.style.overflow = overflow;
      root?.removeAttribute("inert");
      if (previous && document.contains(previous)) previous.focus();
    };
  }, []);

  useEffect(() => {
    const onKey = (e: KeyboardEvent) => {
      if (e.key === "Escape" && !busy) onClose();
    };
    document.addEventListener("keydown", onKey);
    return () => document.removeEventListener("keydown", onKey);
  }, [busy, onClose]);

  const change = (value: string) => {
    setPassword(value);
    setCopied(false);
    setError("");
  };

  const copy = () => {
    navigator.clipboard.writeText(password).then(
      () => setCopied(true),
      () => setError(t("کپی نشد. گذرواژه را دستی کپی کنید.", "Could not copy. Copy the password by hand.")),
    );
  };

  const submit = async (e: FormEvent) => {
    e.preventDefault();
    if (busy) return;
    if (password.length < 8) return setError(t("گذرواژه باید دست‌کم ۸ نویسه باشد.", "Password must be at least 8 characters."));
    setBusy(true);
    setError("");
    try {
      const r = await api.adminSetPassword(user.id, password, !signOut);
      notify(
        r.revoked > 0
          ? t(`گذرواژه تغییر کرد و ${fmtNum(r.revoked)} نشست بسته شد.`, `Password changed and ${fmtNum(r.revoked)} sessions signed out.`)
          : t("گذرواژه تغییر کرد.", "Password changed."),
        true,
      );
      onSaved?.();
      onClose();
    } catch (err) {
      setError(err instanceof ApiError ? err.message : t("تغییر گذرواژه ناموفق بود.", "Could not change the password."));
      setBusy(false);
    }
  };

  return createPortal(
    <div className="confirm-backdrop">
      <form className="confirm-panel" role="dialog" aria-modal="true" aria-labelledby={titleId} onSubmit={submit} noValidate>
        <div className="confirm-icon" aria-hidden="true">
          <IconKey width={22} height={22} />
        </div>
        <div className="confirm-text">
          <h2 id={titleId} className="confirm-title">
            {t("گذرواژه‌ی تازه", "Set a new password")}
          </h2>
          <p className="confirm-message">
            <bdi>{user.name}</bdi> <bdi dir="ltr">{user.email}</bdi>
          </p>
        </div>
        <div className="password-body">
          {error && (
            <div className="form-error" role="alert">
              {error}
            </div>
          )}
          <label className="field">
            <span>{t("گذرواژه‌ی تازه (دست‌کم ۸ نویسه)", "New password (at least 8 characters)")}</span>
            <div className="password">
              <input ref={input} type={show ? "text" : "password"} dir="ltr" value={password} maxLength={100} disabled={busy} autoComplete="new-password" onChange={(e) => change(e.target.value)} />
              <button type="button" className="icon-button" onClick={() => setShow((s) => !s)} aria-label={show ? t("پنهان کردن گذرواژه", "Hide password") : t("نمایش گذرواژه", "Show password")}>
                {show ? <IconEyeOff width={18} height={18} /> : <IconEye width={18} height={18} />}
              </button>
            </div>
          </label>
          <div className="password-tools">
            <button
              type="button"
              className="button small"
              disabled={busy}
              onClick={() => {
                change(generate());
                setShow(true);
              }}
            >
              {t("ساخت گذرواژه‌ی تصادفی", "Generate")}
            </button>
            <button type="button" className="button small ghost" onClick={copy} disabled={busy || !password}>
              {copied ? <IconCheck width={15} height={15} /> : <IconCopy width={15} height={15} />}
              {copied ? t("کپی شد", "Copied") : t("کپی", "Copy")}
            </button>
          </div>
          <Checkbox disabled={busy} checked={signOut} onChange={setSignOut} label={t("خروج از همه‌ی دستگاه‌ها", "Sign out of all devices")} hint={t("کلیدهای API و برنامه‌های متصل دست نمی‌خورند.", "API keys and connected apps are not affected.")} />
        </div>
        <div className="confirm-actions">
          <button type="button" className="button ghost" onClick={onClose} disabled={busy}>
            {t("انصراف", "Cancel")}
          </button>
          <button type="submit" className="button primary" disabled={busy || !password}>
            {busy ? t("در حال ذخیره…", "Saving…") : t("ذخیره‌ی گذرواژه", "Save password")}
          </button>
        </div>
      </form>
    </div>,
    document.body,
  );
}
