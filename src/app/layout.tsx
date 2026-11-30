import type { Metadata, Viewport } from "next";
import { Geist, Geist_Mono } from "next/font/google";
import "./globals.css";
import { Toaster } from "@/components/ui/toaster";

const geistSans = Geist({
  variable: "--font-geist-sans",
  subsets: ["latin"],
});

const geistMono = Geist_Mono({
  variable: "--font-geist-mono",
  subsets: ["latin"],
});

export const metadata: Metadata = {
  title: "Orka's Tarot",
  description:
    "Tarot readings with five spreads, a full 78-card deck with upright & reversed readings and selectable card artwork.",
  keywords: ["tarot", "Orka's Tarot", "tarot reading", "Celtic Cross", "deck browser"],
  icons: {
    // Raw "#" colours: encodeURIComponent does the escaping (pre-escaped %23 was double-encoded).
    // The star is a path, not a text glyph, so it doesn't depend on installed fonts.
    icon:
      "data:image/svg+xml," +
      encodeURIComponent(
        '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 32 32">' +
          '<defs><linearGradient id="g" x1="0" y1="0" x2="0" y2="1">' +
          '<stop offset="0" stop-color="#fff1b8"/><stop offset="0.5" stop-color="#f6cf55"/><stop offset="1" stop-color="#d49b2a"/>' +
          "</linearGradient></defs>" +
          '<rect width="32" height="32" rx="7" fill="#0a1433"/>' +
          '<path d="M16 4 L18.6 13.4 L28 16 L18.6 18.6 L16 28 L13.4 18.6 L4 16 L13.4 13.4 Z" fill="url(#g)"/>' +
          "</svg>"
      ),
  },
};

export const viewport: Viewport = {
  width: "device-width",
  initialScale: 1,
  viewportFit: "cover", // lets the layout use the safe-area insets on notched phones
  themeColor: "#0a1433", // browser toolbar matches the deep blue background
};

export default function RootLayout({
  children,
}: Readonly<{
  children: React.ReactNode;
}>) {
  return (
    <html lang="en" suppressHydrationWarning>
      <head>
        {/* Theme typography: Cinzel (headings) + Lora (reading text) */}
        <link rel="preconnect" href="https://fonts.googleapis.com" />
        <link rel="preconnect" href="https://fonts.gstatic.com" crossOrigin="anonymous" />
        {/* eslint-disable-next-line @next/next/no-page-custom-font -- App Router: root layout wraps every page */}
        <link
          rel="stylesheet"
          href="https://fonts.googleapis.com/css2?family=Cinzel:wght@500;600;700&family=Lora:ital,wght@0,400;0,500;0,600;0,700;1,400;1,500&display=swap"
        />
      </head>
      <body
        className={`${geistSans.variable} ${geistMono.variable} antialiased bg-background text-foreground`}
      >
        {children}
        <Toaster />
      </body>
    </html>
  );
}
