// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {Script} from "forge-std/Script.sol";

contract HelperConfig is Script {
    struct NetworkConfig {
        address treasury;
        address admin;
        address oracle;
        address usdt;
        address usdc;
    }

    NetworkConfig public activeNetworkConfig;

    // Chain IDs
    uint256 constant ARBITRUM_SEPOLIA_CHAIN_ID = 421614;
    uint256 constant ARBITRUM_MAINNET_CHAIN_ID = 42161;

    uint256 constant BASE_SEPOLIA_CHAIN_ID = 84532;
    uint256 constant BASE_MAINNET_CHAIN_ID = 8453;

    constructor() {
        if (block.chainid == ARBITRUM_SEPOLIA_CHAIN_ID) {
            activeNetworkConfig = getArbitrumSepoliaConfig();
        } else if (block.chainid == ARBITRUM_MAINNET_CHAIN_ID) {
            activeNetworkConfig = getArbitrumMainnetConfig();
        } else if (block.chainid == BASE_SEPOLIA_CHAIN_ID) {
            activeNetworkConfig = getBaseSepoliaConfig();
        } else if (block.chainid == BASE_MAINNET_CHAIN_ID) {
            activeNetworkConfig = getBaseMainnetConfig();
        } else {
            activeNetworkConfig = getAnvilConfig();
        }
    }

    function getArbitrumSepoliaConfig()
        public
        view
        returns (NetworkConfig memory)
    {
        return
            NetworkConfig({
                treasury: vm.addr(vm.envUint("TREASURY_ADDRESS")),
                admin: vm.addr(vm.envUint("INITIAL_ADMIN")),
                oracle: vm.addr(vm.envUint("ORACLE_PRIVATE_KEY")),
                usdt: 0x30fA2FbE15c1EaDfbEF28C188b7B8dbd3c1Ff2eB, // Arbitrum Sepolia USDT address
                usdc: 0xf3C3351D6Bd0098EEb33ca8f830FAf2a141Ea2E1 // Arbitrum Sepolia USDC address
            });
    }

    /*
treasury: vm.envAddress("TREASURY_ADDRESS"),
admin: vm.envAddress("INITIAL_ADMIN"),
oracle: vm.addr(vm.envUint("ORACLE_PRIVATE_KEY")),
*/

    function getArbitrumMainnetConfig()
        public
        pure
        returns (NetworkConfig memory)
    {
        return
            NetworkConfig({
                treasury: 0x0000000000000000000000000000000000000000, // Your mainnet treasury
                admin: 0x0000000000000000000000000000000000000000,
                oracle: 0x0000000000000000000000000000000000000000,
                usdt: 0xFd086bC7CD5C481DCC9C85ebE478A1C0b69FCbb9, // Arbitrum USDT
                usdc: 0xaf88d065e77c8cC2239327C5EDb3A432268e5831 // Arbitrum USDC
            });
    }

    function getBaseSepoliaConfig() public view returns (NetworkConfig memory) {
        return
            NetworkConfig({
                treasury: vm.addr(vm.envUint("TREASURY_ADDRESS")),
                admin: vm.addr(vm.envUint("INITIAL_ADMIN")),
                oracle: vm.addr(vm.envUint("ORACLE_PRIVATE_KEY")),
                usdt: 0x323e78f944A9a1FcF3a10efcC5319DBb0bB6e673, // Base Sepolia USDT address
                usdc: 0x036CbD53842c5426634e7929541eC2318f3dCF7e // Base Sepolia USDC address
            });
    }

    function getBaseMainnetConfig() public pure returns (NetworkConfig memory) {
        return
            NetworkConfig({
                treasury: 0x0000000000000000000000000000000000000000, // Your mainnet treasury
                admin: 0x0000000000000000000000000000000000000000,
                oracle: 0x0000000000000000000000000000000000000000,
                usdt: 0xFd086bC7CD5C481DCC9C85ebE478A1C0b69FCbb9, // Base USDT
                usdc: 0xaf88d065e77c8cC2239327C5EDb3A432268e5831 // Base USDC
            });
    }

    function getAnvilConfig() public returns (NetworkConfig memory) {
        // For local testing
        address treasury = makeAddr("treasury");
        address admin = makeAddr("admin");
        address oracle = makeAddr("oracle");

        return
            NetworkConfig({
                treasury: treasury,
                admin: admin,
                oracle: oracle,
                usdt: address(0),
                usdc: address(0)
            });
    }

    function getActiveNetworkConfig()
        public
        view
        returns (NetworkConfig memory)
    {
        return activeNetworkConfig;
    }
}
