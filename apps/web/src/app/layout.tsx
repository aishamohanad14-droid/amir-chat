import type { Metadata } from "next";
import "./globals.css";

export const metadata: Metadata = {
  title: "AMIR CHAT — Live rooms",
  description: "Sign in to discover live AMIR CHAT rooms.",
};

export default function RootLayout({ children }: LayoutProps<"/">) {
  return (
    <html lang="en" dir="ltr">
      <body>{children}</body>
    </html>
  );
}
