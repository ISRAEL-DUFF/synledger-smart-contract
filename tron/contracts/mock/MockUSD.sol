// SPDX-License-Identifier: MIT
pragma solidity ^0.8.0;

import "@openzeppelin/contracts/token/ERC20/ERC20.sol";

// initial supply = 1000000

contract MockUSDC is ERC20 {
    constructor(uint256 initialSupply) ERC20("USD Coin", "USDC") {
        uint8 decimalUnits = 6;
        _mint(msg.sender, initialSupply * 10 ** decimalUnits);
    }
}

contract MockUSDT is ERC20 {
    constructor(uint256 initialSupply) ERC20("Tether USD", "USDT") {
        uint8 decimalUnits = 6;
        _mint(msg.sender, initialSupply * 10 ** decimalUnits);
    }
}
