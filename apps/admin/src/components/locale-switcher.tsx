"use client";

export function LocaleSwitcher() {
  const setLocale = (locale: "en" | "ar") => {
    document.documentElement.lang = locale;
    document.documentElement.dir = locale === "ar" ? "rtl" : "ltr";
  };

  return (
    <div className="flex gap-2" aria-label="Admin language">
      <button type="button" onClick={() => setLocale("en")}>EN</button>
      <button type="button" onClick={() => setLocale("ar")}>ع</button>
    </div>
  );
}
