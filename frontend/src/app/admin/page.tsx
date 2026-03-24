"use client";

import { useState } from "react";
import { useWriteContract, useWaitForTransactionReceipt, useReadContract } from "wagmi";
import { CONTRACT_ADDRESSES, isDeployed } from "@/lib/contracts";
import { Field } from "@/components/Field";
import { TxButton } from "@/components/TxButton";
import MarketplaceAbi from "@/abis/NFTMarketplace.json";

export default function AdminPage() {
  const mktAddr = CONTRACT_ADDRESSES.marketplace;
  const [newFeeBps, setNewFeeBps] = useState("");
  const [newRecipient, setNewRecipient] = useState("");

  const { writeContract, data: hash, isPending, error, reset } = useWriteContract();
  const { isLoading: isConfirming, isSuccess } = useWaitForTransactionReceipt({ hash });

  const { data: feeBps } = useReadContract({ address: mktAddr, abi: MarketplaceAbi, functionName: "platformFeeBps" });
  const { data: feeRecipient } = useReadContract({ address: mktAddr, abi: MarketplaceAbi, functionName: "feeRecipient" });
  const { data: paused } = useReadContract({ address: mktAddr, abi: MarketplaceAbi, functionName: "paused" });
  const { data: accFees } = useReadContract({ address: mktAddr, abi: MarketplaceAbi, functionName: "accumulatedFees" });

  function setPlatformFee() {
    writeContract({ address: mktAddr, abi: MarketplaceAbi, functionName: "setPlatformFee", args: [BigInt(newFeeBps)] });
  }
  function setFeeRecipient() {
    writeContract({ address: mktAddr, abi: MarketplaceAbi, functionName: "setFeeRecipient", args: [newRecipient as `0x${string}`] });
  }
  function pause() {
    writeContract({ address: mktAddr, abi: MarketplaceAbi, functionName: "pause" });
  }
  function unpause() {
    writeContract({ address: mktAddr, abi: MarketplaceAbi, functionName: "unpause" });
  }
  function withdrawFees() {
    writeContract({ address: mktAddr, abi: MarketplaceAbi, functionName: "withdrawFees" });
  }

  if (!isDeployed(mktAddr)) {
    return <p className="text-yellow-400 text-sm">Marketplace address not set in .env.local</p>;
  }

  const feeEth = accFees ? (Number(accFees as bigint) / 1e18).toFixed(6) : "—";

  return (
    <div className="space-y-8 max-w-lg">
      <h1 className="text-xl font-bold">Admin Panel</h1>

      {/* Stats */}
      <div className="grid grid-cols-2 gap-3">
        {[
          { label: "Platform Fee",  value: feeBps !== undefined ? `${feeBps} bps (${Number(feeBps) / 100}%)` : "…" },
          { label: "Fee Recipient", value: feeRecipient ? `${(feeRecipient as string).slice(0, 10)}…` : "…" },
          { label: "Status",        value: paused === undefined ? "…" : paused ? "⏸ Paused" : "▶ Active" },
          { label: "Accumulated Fees", value: `${feeEth} ETH` },
        ].map((s) => (
          <div key={s.label} className="rounded-md border border-gray-800 bg-gray-900 px-4 py-3">
            <p className="text-xs text-gray-500 uppercase tracking-wide">{s.label}</p>
            <p className="mt-1 font-medium text-sm">{s.value}</p>
          </div>
        ))}
      </div>

      {/* Pause / Unpause */}
      <section className="space-y-2">
        <h2 className="text-sm font-semibold text-gray-300 uppercase tracking-wide">Circuit Breaker</h2>
        <div className="flex gap-2">
          <TxButton onClick={() => { reset(); pause(); }} disabled={isPending || isConfirming || Boolean(paused)} hash={hash} label="Pause" className="bg-yellow-700 hover:bg-yellow-600" />
          <TxButton onClick={() => { reset(); unpause(); }} disabled={isPending || isConfirming || !paused} hash={hash} label="Unpause" />
        </div>
      </section>

      {/* Platform Fee */}
      <section className="space-y-3">
        <h2 className="text-sm font-semibold text-gray-300 uppercase tracking-wide">Platform Fee (max 1000 bps)</h2>
        <Field label="New fee BPS" value={newFeeBps} onChange={setNewFeeBps} type="number" placeholder="250" />
        <TxButton onClick={() => { reset(); setPlatformFee(); }} disabled={isPending || isConfirming || !newFeeBps} hash={hash} label="Set Fee" />
      </section>

      {/* Fee Recipient */}
      <section className="space-y-3">
        <h2 className="text-sm font-semibold text-gray-300 uppercase tracking-wide">Fee Recipient</h2>
        <Field label="New recipient" value={newRecipient} onChange={setNewRecipient} placeholder="0x…" />
        <TxButton onClick={() => { reset(); setFeeRecipient(); }} disabled={isPending || isConfirming || !newRecipient} hash={hash} label="Set Recipient" />
      </section>

      {/* Withdraw */}
      <section className="space-y-2">
        <h2 className="text-sm font-semibold text-gray-300 uppercase tracking-wide">Withdraw Fees</h2>
        <TxButton onClick={() => { reset(); withdrawFees(); }} disabled={isPending || isConfirming || !accFees || accFees === 0n} hash={hash} label={`Withdraw ${feeEth} ETH`} />
      </section>

      {isSuccess && <p className="text-sm text-green-400">✓ Success — tx: {hash?.slice(0, 10)}…</p>}
      {error && <p className="text-sm text-red-400 break-all">{error.message}</p>}
    </div>
  );
}
