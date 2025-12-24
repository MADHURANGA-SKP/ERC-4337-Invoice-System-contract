// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

// Import Forge's Script base contract for deployment scripts
import "forge-std/Script.sol";
// Import the InvoiceFactory contract to deploy
import "../src/invoice/InvoiceFactory.sol";
// Import the SimpleAccount contract to deploy
import "../src/account/SimpleAccount.sol";
// Import the SimpleAccountFactory contract to deploy
import "../src/account/SimpleAccountFactory.sol";
// Import the Paymaster contract to deploy
import "../src/Paymaster.sol";
// Import IEntryPoint interface for ERC-4337 compatibility
import "lib/account-abstraction/contracts/interfaces/IEntryPoint.sol";

// Deployment script for the complete invoice system
contract DeployInvoiceSystem is Script {
    // Main deployment function executed by Forge
    function run() external {
        // Read deployer's private key from environment variable
        uint256 key = vm.envUint("PRIVATE_KEY");
        // Start broadcasting transactions (all subsequent contract calls will be sent to the network)
        vm.startBroadcast(key);

        // Reference the existing EntryPoint contract on the network
        // This is the ERC-4337 EntryPoint - either bundler-provided or self-deployed
        IEntryPoint entryPoint = IEntryPoint(
            0x4337084D9E255Ff0702461CF8895CE9E3b5Ff108  // Standard EntryPoint address
        );

        console.log("=== Deploying Complete ERC-4337 Invoice System ===");
        console.log("EntryPoint:", address(entryPoint));
        console.log("");

        // Deploy SimpleAccountFactory (for user wallets)
        console.log("1. Deploying SimpleAccountFactory...");
        SimpleAccountFactory accountFactory = new SimpleAccountFactory(entryPoint);
        console.log("   AccountFactory:", address(accountFactory));
        console.log("   Account Implementation:", accountFactory.accountImplementation());
        console.log("");

        // Deploy InvoiceFactory (for invoices)
        console.log("2. Deploying InvoiceFactory...");
        InvoiceFactory invoiceFactory = new InvoiceFactory();
        console.log("   InvoiceFactory:", address(invoiceFactory));
        console.log("   Invoice Implementation:", invoiceFactory.implementation());
        console.log("");

        // Deploy Paymaster (gas sponsor)
        console.log("3. Deploying Paymaster...");
        Paymaster paymaster = new Paymaster(entryPoint);
        console.log("   Paymaster:", address(paymaster));
        console.log("");

        // Fund the Paymaster (MUST happen BEFORE stopBroadcast!)
        console.log("4. Funding Paymaster with 5 ETH...");
        paymaster.deposit{value: 5 ether}();
        uint256 paymasterBalance = paymaster.getDeposit();
        console.log("   Paymaster Balance:", paymasterBalance / 1e18, "ETH");
        console.log("");

        // Stop broadcasting transactions (all deployments and funding complete)
        vm.stopBroadcast();

        // Summary
        console.log("=== Deployment Complete ===");
        console.log("");
        console.log("Add these to your .env file:");
        console.log("");
        console.log("ENTRY_POINT_ADDRESS=", address(entryPoint));
        console.log("ACCOUNT_FACTORY_ADDRESS=", address(accountFactory));
        console.log("INVOICE_FACTORY_ADDRESS=", address(invoiceFactory));
        console.log("PAYMASTER_ADDRESS=", address(paymaster));
        console.log("");

        // Write to file for easy copying
        vm.writeFile(
            "deployed-addresses.txt",
            string.concat(
                "ENTRY_POINT_ADDRESS=", vm.toString(address(entryPoint)), "\n",
                "ACCOUNT_FACTORY_ADDRESS=", vm.toString(address(accountFactory)), "\n",
                "INVOICE_FACTORY_ADDRESS=", vm.toString(address(invoiceFactory)), "\n",
                "PAYMASTER_ADDRESS=", vm.toString(address(paymaster)), "\n"
            )
        );
        
        console.log("Addresses saved to: deployed-addresses.txt");
    }
}