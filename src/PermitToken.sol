// SPDX-License-Identifier: MIT
// Author: Kevin Leon Smith
// Last Updated: March 12, 2026
// aderyn-ignore-next-line(push-zero-opcode)
pragma solidity 0.8.24;

import "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import "@openzeppelin/contracts/token/ERC20/extensions/ERC20Permit.sol";
import "@openzeppelin/contracts/access/Ownable.sol";

// aderyn-ignore-next-line(centralization-risk)
contract PermitToken is ERC20, ERC20Permit, Ownable {
    constructor() ERC20("PermitToken", "PMTK") ERC20Permit("PermitToken") Ownable(msg.sender) {}

    function mint(address to, uint256 amount)
        external
        // aderyn-ignore-next-line(centralization-risk)
        onlyOwner
    {
        _mint(to, amount);
    }
}
