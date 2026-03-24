"use client";

import { useState } from "react";
import { useWriteContract, useWaitForTransactionReceipt, useConnection } from "wagmi";
import { parseEther } from "viem";
import { CONTRACT_ADDRESSES, isDeployed } from "@/lib/contracts";
import { Field } from "@/components/Field";
import { TxButton } from "@/components/TxButton";
import SimpleNFTAbi from "@/abis/SimpleNFT.json";
import EnumerableNFTAbi from "@/abis/EnumerableNFTUpgradeable.json";
import RoyaltyNFTAbi from "@/abis/RoyaltyNFTUpgradeable.json";

type Tab = "simple" | "enumerable" | "royalty";

export default function MintPage() {
  const [tab, setTab] = useState<Tab>("simple");
  const [to, setTo] = useState("");
  const [uri, setUri] = useState("");
  const [royaltyBps, setRoyaltyBps] = useState("500");
  const { address } = useConnection();

  const { writeContract, data: hash, isPending, error } = useWriteContract();

  const { isLoading: isConfirming, isSuccess } = useWaitForTransactionReceipt({ hash });

  const recipient = (to || address || "") as `0x${string}`;

  function mint() {
    if (tab === "simple") {
      writeContract({
        address: CONTRACT_ADDRESSES.simpleNft,
        abi: SimpleNFTAbi,
        functionName: "safeMint",
        args: [recipient, uri],
      });
    } else if (tab === "enumerable") {
      writeContract({
        address: CONTRACT_ADDRESSES.enumerableNft,
        abi: EnumerableNFTAbi,
        functionName: "safeMint",
        args: [recipient, uri],
      });
    } else {
      writeContract({
        address: CONTRACT_ADDRESSES.royaltyNft,
        abi: RoyaltyNFTAbi,
        functionName: "safeMint",
        args: [recipient, uri, BigInt(royaltyBps)],
      });
    }
  }

  const contractAddr =
    tab === "simple"   ? CONTRACT_ADDRESSES.simpleNft :
    tab === "enumerable" ? CONTRACT_ADDRESSES.enumerableNft :
    CONTRACT_ADDRESSES.royaltyNft;

  const tabs: { id: Tab; label: string }[] = [
    { id: "simple", label: "SimpleNFT" },
    { id: "enumerable", label: "EnumerableNFT" },
    { id: "royalty", label: "RoyaltyNFT" },
  ];

  return (
    <div className="space-y-6 max-w-lg">
      <h1 className="text-xl font-bold">Mint NFT</h1>

      <div className="flex gap-2">
        {tabs.map((t) => (
          <button
            key={t.id}
            onClick={() => setTab(t.id)}
            className={`rounded-md px-3 py-1.5 text-sm font-medium transition-colors
              ${tab === t.id ? "bg-blue-600 text-white" : "bg-gray-800 text-gray-400 hover:text-white"}`}
          >
            {t.label}
          </button>
        ))}
      </div>

      {!isDeployed(contractAddr) && (
        <p className="text-sm text-yellow-400">Contract address not set in .env.local</p>
      )}

      <div className="space-y-4">
        <Field label="Recipient (defaults to connected wallet)" value={to} onChange={setTo} placeholder="0x…" />
        <Field label="Token URI" value={uri} onChange={setUri} placeholder="ipfs://…" />
        {tab === "royalty" && (
          <Field label="Royalty BPS (e.g. 500 = 5%)" value={royaltyBps} onChange={setRoyaltyBps} type="number" />
        )}
      </div>

      <TxButton
        onClick={mint}
        disabled={isPending || isConfirming || !isDeployed(contractAddr) || !uri}
        hash={hash}
        label="Mint"
        pendingLabel="Confirming…"
      />

      {isSuccess && (
        <p className="text-sm text-green-400">✓ Minted — tx: {hash?.slice(0, 10)}…</p>
      )}
      {error && (
        <p className="text-sm text-red-400 break-all">{error.message}</p>
      )}
    </div>
  );
}
