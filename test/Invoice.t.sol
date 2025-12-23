// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import "forge-std/Test.sol";
import "../src/account/InvoiceFactory.sol";
import "../src/account/Invoice.sol";

contract InvoiceTest is Test {
    
    InvoiceFactory factory;
    
    address buyer = address(0x1);
    address seller = address(0x2);
    
    function setUp() public {
        factory = new InvoiceFactory();
    }
    
    function testCreateInvoice() public {
        vm.prank(buyer); // Simulate call from buyer's smart account
        address invoiceAddr = factory.createInvoice(
            seller,
            "Pro Plan",
            1 ether
        );
        
        // Verify
        assertTrue(invoiceAddr != address(0), "Invoice not created");
        assertTrue(factory.isInvoice(invoiceAddr), "Not tracked");
        
        Invoice invoice = Invoice(invoiceAddr);
        assertEq(invoice.buyer(), buyer);
        assertEq(invoice.seller(), seller);
        assertEq(invoice.itemName(), "Pro Plan");
        assertEq(invoice.amount(), 1 ether);
        assertFalse(invoice.isPaid());
    }
    
    function testMarkAsPaid() public {
        vm.prank(buyer);
        address invoiceAddr = factory.createInvoice(seller, "Test", 1 ether);
        
        Invoice invoice = Invoice(invoiceAddr);
        
        // Mark as paid
        vm.prank(buyer);
        invoice.markAsPaid();
        
        assertTrue(invoice.isPaid());
    }
    
    function testOnlyBuyerCanMarkPaid() public {
        vm.prank(buyer);
        address invoiceAddr = factory.createInvoice(seller, "Test", 1 ether);
        
        Invoice invoice = Invoice(invoiceAddr);
        
        // Attacker tries to mark paid
        vm.prank(address(0x999));
        vm.expectRevert("Only buyer");
        invoice.markAsPaid();
    }
    
    function testGetUserInvoices() public {
        // Create 3 invoices
        vm.startPrank(buyer);
        factory.createInvoice(seller, "Item 1", 0.1 ether);
        factory.createInvoice(seller, "Item 2", 0.2 ether);
        factory.createInvoice(seller, "Item 3", 0.3 ether);
        vm.stopPrank();
        
        // Get invoices
        address[] memory invoices = factory.getUserInvoices(buyer);
        
        assertEq(invoices.length, 3);
        assertEq(factory.getUserInvoiceCount(buyer), 3);
    }
    
    function testFactoryTracksInvoices() public {
        vm.prank(buyer);
        address invoice1 = factory.createInvoice(seller, "A", 1 ether);
        
        assertTrue(factory.isInvoice(invoice1));
        assertFalse(factory.isInvoice(address(0x999)));
    }
}