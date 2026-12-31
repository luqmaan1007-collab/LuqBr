import type { Metadata } from "next";
import "./globals.css";
import { RevenueCatProvider } from "./providers/RevenueCatProvider";

export const metadata: Metadata = {
  title: "LuqOS — Business, in one place",
  description: "A simpler operating system for running a service business.",
};

export default function RootLayout({ children }: Readonly<{ children: React.ReactNode }>) {
  return <html lang="en"><body><RevenueCatProvider>{children}</RevenueCatProvider></body></html>;
}