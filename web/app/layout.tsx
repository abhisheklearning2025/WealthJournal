import type { Metadata, Viewport } from "next";
import "./globals.css";

export const metadata: Metadata = {
  title: "Net Worth — a quiet check-in",
  description: "A private, India-first manual net-worth tracker. All data stays on your device.",
};

export const viewport: Viewport = {
  width: "device-width",
  initialScale: 1,
  viewportFit: "cover",
  themeColor: "#2E8B7F",
};

export default function RootLayout({
  children,
}: Readonly<{ children: React.ReactNode }>) {
  // data-theme is set to the persisted value on the client after hydration;
  // suppressHydrationWarning avoids a mismatch warning on that attribute.
  return (
    <html lang="en" data-theme="light" suppressHydrationWarning>
      <body>{children}</body>
    </html>
  );
}
