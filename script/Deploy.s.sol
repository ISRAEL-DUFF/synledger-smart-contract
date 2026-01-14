// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {Script} from "forge-std/Script.sol";
import {PaymentEscrow} from "../src/PaymentEscrow.sol";
import {ExpenseVerifier} from "../src/ExpenseVerifier.sol";
import {HelperConfig} from "./HelperConfig.s.sol";
import {console} from "forge-std/console.sol";

contract DeployScript is Script {
    function run()
        external
        returns (PaymentEscrow, ExpenseVerifier, HelperConfig)
    {
        HelperConfig helperConfig = new HelperConfig();
        HelperConfig.NetworkConfig memory config = helperConfig
            .getActiveNetworkConfig();

        vm.startBroadcast();

        // Deploy Payment Escrow
        PaymentEscrow paymentEscrow = new PaymentEscrow(config.treasury);

        // Deploy Expense Verifier
        ExpenseVerifier expenseVerifier = new ExpenseVerifier();

        // Set up roles
        paymentEscrow.grantRole(paymentEscrow.ORACLE_ROLE(), config.oracle);
        expenseVerifier.grantRole(expenseVerifier.ORACLE_ROLE(), config.oracle);

        // Set supported tokens
        paymentEscrow.setSupportedToken(config.usdt, true);
        paymentEscrow.setSupportedToken(config.usdc, true);

        vm.stopBroadcast();

        // Log deployment addresses
        console.log("PaymentEscrow deployed at:", address(paymentEscrow));
        console.log("ExpenseVerifier deployed at:", address(expenseVerifier));

        return (paymentEscrow, expenseVerifier, helperConfig);
    }
}
