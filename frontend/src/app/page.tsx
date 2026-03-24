"use client";

import Link from "next/link";
import { CONTRACT_ADDRESSES, isDeployed } from "@/lib/contracts";

const sections = [
  { href: "/mint",        title: "Mint NFTs",      desc: "Mint SimpleNFT, EnumerableNFT, or RoyaltyNFT tokens.",          addr: CONTRACT_ADDRESSES.simpleNft },
  { href: "/marketplace", title: "Marketplace",    desc: "Browse listings, buy NFTs, and manage offers.",                 addr: CONTRACT_ADDRESSES.marketplace },
  { href: "/my-nfts",    title: "My NFTs",         desc: "View your holdings and list them for sale.",                    addr: CONTRACT_ADDRESSES.enumerableNft },
  { href: "/drop",       title: "Creator Drop",    desc: "Mint with a signed voucher from the creator.",                  addr: CONTRACT_ADDRESSES.creatorDrop },
  { href: "/admin",      title: "Admin",           desc: "Pause contracts, update fees, and manage platform settings.",   addr: CONTRACT_ADDRESSES.marketplace },
] as const;

export default function Home() {
  const anyDeployed = sections.some((s) => isDeployed(s.addr));
  return (
    <div className="space-y-8">
      <div>
        <h1 className="text-2xl font-bold">NFT Marketplace</h1>
        <p className="mt-1 text-gray-400 text-sm">
          Upgradeable on-chain marketplace with ERC-721 + ERC-2981 royalty support.
        </p>
      </div>

      {!anyDeployed && (
        <div className="rounded-md border border-yellow-700 bg-yellow-950/40 px-4 py-3 text-sm text-yellow-300">
          <strong>Setup required:</strong> deploy contracts, then copy{" "}
          <code className="font-mono">.env.local.example</code> to{" "}
          <code className="font-mono">.env.local</code> and fill in the addresses.
        </div>
      )}

      <div className="grid grid-cols-1 sm:grid-cols-2 gap-4">
        {sections.map((s) => (
          <Link
            key={s.href}
            href={s.href}
            className="rounded-lg border border-gray-800 bg-gray-900 p-5 hover:border-blue-600 transition-colors"
          >
            <div className="flex items-start justify-between">
              <h2 className="font-semibold">{s.title}</h2>
              {isDeployed(s.addr)
                ? <span className="text-xs text-green-400">● deployed</span>
                : <span className="text-xs text-gray-600">○ not set</span>}
            </div>
            <p className="mt-1 text-sm text-gray-400">{s.desc}</p>
          </Link>
        ))}
      </div>
    </div>
  );
}
