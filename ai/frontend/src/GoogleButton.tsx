import { IconGoogle } from "./icons";
import { t } from "./i18n";

export function GoogleButton({ busy, disabled, onClick, submit }: { busy: boolean; disabled: boolean; onClick?: () => void; submit?: boolean }) {
  return (
    <button type={submit ? "submit" : "button"} className="google-button" disabled={disabled} onClick={onClick}>
      <span className="google-mark">{busy ? <span className="spinner" /> : <IconGoogle />}</span>
      {t("ادامه با Google", "Continue with Google")}
    </button>
  );
}
