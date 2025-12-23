// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import "@openzeppelin/contracts/proxy/Clones.sol";
import "./Invoice.sol";

contract InvoiceFactory {
    using Clones for address;
    
    address public immutable implementation;
    mapping(address => address[]) public userInvoices;
    mapping(address => bool) public isInvoice;
    uint256 public totalInvoices;

    event InvoiceCreated(
        address indexed invoice,
        address indexed buyer,
        address indexed seller,
        string itemName,
        uint256 amount
    );

    
    constructor() {
        implementation = address(new Invoice());
    }
    
    function createInvoice(
        address seller,
        string memory itemName,
        uint256 amount
    ) external returns (address) {
        require(seller != address(0), "seller=0");
        require(amount > 0, "amount=0");
        require(bytes(itemName).length > 0, "itemName empty");

        // msg.sender = buyer's smart account
        address buyer = msg.sender;
        
        // Clone implementation (cheap!)
        address clone = implementation.clone();
        
        // Initialize the clone
        Invoice(clone).initialize(buyer, seller, itemName, amount);
        
        // Track
        userInvoices[buyer].push(clone);
        isInvoice[clone] = true;
        totalInvoices++;
        
        emit InvoiceCreated(clone, buyer, seller, itemName, amount);
        
        return clone;
    }
    
    function getUserInvoices(address user) 
        external 
        view 
        returns (address[] memory) 
    {
        return userInvoices[user];
    }

    function getUserInvoiceCount(address user) 
        external 
        view 
        returns (uint256) 
    {
        return userInvoices[user].length;
    }
}