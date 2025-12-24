// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

// Import Forge's testing framework with assertions and VM cheatcodes
import "forge-std/Test.sol";
// Import the InvoiceFactory contract to test
import "../src/invoice/InvoiceFactory.sol";
// Import the Invoice contract to test individual invoice functionality
import "../src/invoice/Invoice.sol";

// Test suite for Invoice and InvoiceFactory contracts
contract InvoiceTest is Test {
    
    // Factory instance to be tested
    InvoiceFactory factory;
    
    // Test addresses simulating buyer and seller
    address buyer = address(0x1);
    address seller = address(0x2);
    
    // Setup function runs before each test
    function setUp() public {
        // Deploy a fresh InvoiceFactory for each test
        factory = new InvoiceFactory();
    }
    
    // Test: Creating an invoice and verifying all fields are set correctly
    function testCreateInvoice() public {
        // Simulate the next call coming from the buyer's address
        vm.prank(buyer);
        // Create an invoice for a "Pro Plan" worth 1 ETH
        address invoiceAddr = factory.createInvoice(
            seller,
            "Pro Plan",
            1 ether
        );
        
        // Verify the invoice was created (address is not zero)
        assertTrue(invoiceAddr != address(0), "Invoice not created");
        // Verify the factory tracks this invoice as legitimate
        assertTrue(factory.isInvoice(invoiceAddr), "Not tracked");
        
        // Cast the address to Invoice contract type for testing
        Invoice invoice = Invoice(invoiceAddr);
        // Verify buyer address is correct
        assertEq(invoice.buyer(), buyer);
        // Verify seller address is correct
        assertEq(invoice.seller(), seller);
        // Verify item name is correct
        assertEq(invoice.itemName(), "Pro Plan");
        // Verify amount is correct (1 ETH)
        assertEq(invoice.amount(), 1 ether);
        // Verify invoice starts as unpaid
        assertFalse(invoice.isPaid());
    }
    
    // Test: Buyer can mark an invoice as paid
    function testMarkAsPaid() public {
        // Create an invoice as buyer
        vm.prank(buyer);
        address invoiceAddr = factory.createInvoice(seller, "Test", 1 ether);
        
        // Get the invoice instance
        Invoice invoice = Invoice(invoiceAddr);
        
        // Buyer marks the invoice as paid
        vm.prank(buyer);
        invoice.markAsPaid();
        
        // Verify the invoice is now marked as paid
        assertTrue(invoice.isPaid());
    }
    
    // Test: Only the buyer can mark an invoice as paid (security check)
    function testOnlyBuyerCanMarkPaid() public {
        // Create an invoice as buyer
        vm.prank(buyer);
        address invoiceAddr = factory.createInvoice(seller, "Test", 1 ether);
        
        // Get the invoice instance
        Invoice invoice = Invoice(invoiceAddr);
        
        // Simulate an attacker trying to mark the invoice as paid
        vm.prank(address(0x999));
        // Expect the transaction to revert with "Only buyer" error
        vm.expectRevert("Only buyer");
        invoice.markAsPaid();
    }
    
    // Test: Factory correctly tracks all invoices for a user
    function testGetUserInvoices() public {
        // Start simulating all calls from buyer
        vm.startPrank(buyer);
        // Create three different invoices
        factory.createInvoice(seller, "Item 1", 0.1 ether);
        factory.createInvoice(seller, "Item 2", 0.2 ether);
        factory.createInvoice(seller, "Item 3", 0.3 ether);
        // Stop simulating calls from buyer
        vm.stopPrank();
        
        // Retrieve all invoices for the buyer
        address[] memory invoices = factory.getUserInvoices(buyer);
        
        // Verify the buyer has exactly 3 invoices
        assertEq(invoices.length, 3);
        // Verify the invoice count function returns the same number
        assertEq(factory.getUserInvoiceCount(buyer), 3);
    }
    
    // Test: Factory correctly identifies legitimate vs fake invoices
    function testFactoryTracksInvoices() public {
        // Create one invoice as buyer
        vm.prank(buyer);
        address invoice1 = factory.createInvoice(seller, "A", 1 ether);
        
        // Verify the created invoice is recognized as legitimate
        assertTrue(factory.isInvoice(invoice1));
        // Verify a random address is NOT recognized as a legitimate invoice
        assertFalse(factory.isInvoice(address(0x999)));
    }
}