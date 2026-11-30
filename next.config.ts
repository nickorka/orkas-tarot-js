import type { NextConfig } from "next";
import { networkInterfaces } from "os";

/**
 * Next.js dev blocks dev resources (JS chunks, HMR) requested from any origin
 * other than localhost, so a phone opening http://<pc-ip>:3000 gets a page
 * that never hydrates (no button works). Allow this machine's own LAN IPv4
 * addresses, plus any extra hosts in DEV_ALLOWED_ORIGINS (comma-separated).
 * Only affects `next dev`.
 */
function devOrigins(): string[] {
  const lan = Object.values(networkInterfaces())
    .flat()
    .filter((n) => n && n.family === "IPv4" && !n.internal)
    .map((n) => n!.address);
  const extra = (process.env.DEV_ALLOWED_ORIGINS ?? "")
    .split(",")
    .map((s) => s.trim())
    .filter(Boolean);
  return [...new Set([...lan, ...extra])];
}

const nextConfig: NextConfig = {
  output: "standalone",
  /* config options here */
  typescript: {
    ignoreBuildErrors: true,
  },
  reactStrictMode: false,
  allowedDevOrigins: devOrigins(),
};

export default nextConfig;
