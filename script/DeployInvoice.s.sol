// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import "forge-std/Script.sol";
import "../src/account/InvoiceFactory.sol";
import "../src/account/Paymaster.sol";
import "lib/account-abstraction/contracts/interfaces/IEntryPoint.sol";

contract DeployInvoiceSystem is Script {
    function run() external {
        uint256 key = vm.envUint("PRIVATE_KEY");
        vm.startBroadcast(key);

        // Existing EntryPoint (bundler-provided or your own)
        IEntryPoint entryPoint = IEntryPoint(
            0x4337084D9E255Ff0702461CF8895CE9E3b5Ff108
        );

        // Deploy InvoiceFactory
        InvoiceFactory invoiceFactory = new InvoiceFactory();

        // Deploy Paymaster (wired to InvoiceFactory)
        Paymaster paymaster = new Paymaster(
            entryPoint,
            address(invoiceFactory)
        );

        console.log("EntryPoint:", address(entryPoint));
        console.log("InvoiceFactory:", address(invoiceFactory));
        console.log("Paymaster:", address(paymaster));
        console.log("Invoice Implementation:", invoiceFactory.implementation());

        vm.stopBroadcast();

        // Save for backend
        vm.writeFile(
            "invoice-addresses.txt",
            string.concat(
                "INVOICE_FACTORY=",
                vm.toString(address(invoiceFactory)),
                "\nPAYMASTER=",
                vm.toString(address(paymaster))
            )
        );
    }
}
