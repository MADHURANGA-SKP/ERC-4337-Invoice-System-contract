// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

// Import OpenZeppelin's Clones library for creating minimal proxy clones (EIP-1167)
import "@openzeppelin/contracts/proxy/Clones.sol";
// Import the Invoice contract that will be cloned
import "./Invoice.sol";

contract InvoiceFactory {
    // Enable the .clone() function on address type
    using Clones for address;
    
    // Master Invoice contract address - set once in constructor, never changes (saves gas)
    address public immutable implementation;
    // Maps each user address to their list of invoice addresses
    mapping(address => address[]) public userInvoices;
    // Quick lookup to verify if an address is a legitimate invoice from this factory
    mapping(address => bool) public isInvoice;
    // Total count of all invoices created by this factory
    uint256 public totalInvoices;

    // Event emitted when a new invoice is created
    event InvoiceCreated(
        address indexed invoice,  // Address of the new invoice (searchable)
        address indexed buyer,    // Buyer's address (searchable)
        address indexed seller,   // Seller's address (searchable)
        string itemName,          // Name of the item/service
        uint256 amount            // Invoice amount
    );

    // Constructor deploys one master Invoice contract to be cloned later
    constructor() {
        // Deploy the master Invoice contract and store its address
        implementation = address(new Invoice());
    }
    
    // Creates a new invoice clone for the caller (buyer)
    function createInvoice(
        address seller,           // Seller's address
        string memory itemName,   // Description of item/service
        uint256 amount            // Invoice amount
    ) external returns (address) {
        // Validate seller address is not zero
        require(seller != address(0), "seller=0");
        // Validate amount is greater than zero
        require(amount > 0, "amount=0");
        // Validate item name is not empty
        require(bytes(itemName).length > 0, "itemName empty");

        // The caller (msg.sender) is the buyer - typically a smart account
        address buyer = msg.sender;
        
        // Create a cheap minimal proxy clone of the master Invoice contract
        address clone = implementation.clone();
        
        // Initialize the clone with buyer, seller, item name, and amount
        Invoice(clone).initialize(buyer, seller, itemName, amount);
        
        // Add the new invoice to the buyer's list of invoices
        userInvoices[buyer].push(clone);
        // Mark this address as a legitimate invoice (used by Paymaster for verification)
        isInvoice[clone] = true;
        // Increment the total invoice counter
        totalInvoices++;
        
        // Emit event with all invoice details for off-chain indexing
        emit InvoiceCreated(clone, buyer, seller, itemName, amount);
        
        // Return the address of the newly created invoice
        return clone;
    }
    
    // Returns all invoice addresses created by a specific user
    function getUserInvoices(address user) 
        external 
        view 
        returns (address[] memory) 
    {
        // Return the array of invoice addresses for this user
        return userInvoices[user];
    }

    // Returns the number of invoices created by a specific user
    function getUserInvoiceCount(address user) 
        external 
        view 
        returns (uint256) 
    {
        // Return the length of the user's invoice array
        return userInvoices[user].length;
    }
}