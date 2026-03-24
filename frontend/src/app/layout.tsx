import type { Metadata } from "next";
import { Geist_Mono } from "next/font/google";
import "./globals.css";
import { Providers } from "@/components/Providers";
import { Nav } from "@/components/Nav";

const geistMono = Geist_Mono({ variable: "--font-geist-mono", subsets: ["latin"] });

export const metadata: Metadata = {
  title: "NFT Marketplace",
  description: "On-chain NFT marketplace with upgradeable contracts",
};

export default function RootLayout({ children }: { children: React.ReactNode }) {
  return (
    <html lang="en" className={`${geistMono.variable} h-full antialiased dark`}>
      <body className="min-h-full flex flex-col bg-gray-950 text-gray-100">
        <Providers>
          <Nav />
          <main className="flex-1 px-6 py-8 max-w-5xl mx-auto w-full">{children}</main>
        </Providers>
      </body>
    </html>
  );
}
