"use client";

import { useWaitForTransactionReceipt } from "wagmi";

interface TxButtonProps {
  onClick: () => void;
  disabled?: boolean;
  hash?: `0x${string}`;
  label: string;
  pendingLabel?: string;
  className?: string;
}

export function TxButton({
  onClick,
  disabled,
  hash,
  label,
  pendingLabel = "Confirming…",
  className = "",
}: TxButtonProps) {
  const { isLoading } = useWaitForTransactionReceipt({ hash });
  const busy = isLoading || disabled;

  return (
    <button
      onClick={onClick}
      disabled={busy}
      className={`rounded-md px-4 py-2 text-sm font-medium transition-colors
        ${busy
          ? "bg-gray-700 text-gray-400 cursor-not-allowed"
          : "bg-blue-600 text-white hover:bg-blue-500"
        } ${className}`}
    >
      {isLoading ? pendingLabel : label}
    </button>
  );
}
