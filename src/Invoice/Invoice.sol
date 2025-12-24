// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

// Import OpenZeppelin's Initializable - prevents constructor calls, enables initialize() pattern for clones
import "@openzeppelin/contracts/proxy/utils/Initializable.sol";

/**
 * @title Invoice - Represents a single purchase invoice
 * @notice This contract is CLONED (not deployed fresh) to save gas
 * @dev Uses Initializable because clones can't use constructors
 */
contract Invoice is Initializable {
    
    // === STATE VARIABLES (stored on blockchain permanently) ===
    
    address public buyer;          // Smart account address that created this invoice
    address public seller;         // Company/merchant address receiving payment
    string public itemName;        // What was purchased (e.g., "Pro Plan")
    uint256 public amount;         // Price in wei (1 ETH = 1e18 wei)
    uint256 public createdAt;      // Unix timestamp when invoice was created
    bool public isPaid;            // Payment status: false = unpaid, true = paid

    // === EVENTS (logs stored on blockchain, cheaper than storage) ===
    
    // Emitted when invoice is marked as paid - indexed params are searchable
    event InvoicePaid(address indexed payer, uint256 timestamp);
    
    /**
     * @notice Initialize clone (replaces constructor)
     * @dev Can only be called once per clone
     * 
     * WHY NOT CONSTRUCTOR?
     * - Clones share same bytecode as implementation
     * - Constructor runs when implementation is deployed (only once)
     * - Each clone needs its own unique data
     * - Solution: initialize() called after cloning
     */
    function initialize(
        address _buyer,              // Who's buying (user's smart account)
        address _seller,             // Who's selling (your company)
        string memory _itemName,     // What's being bought
        uint256 _amount              // How much it costs
    ) external initializer {         // initializer = can only run once
        
        // SECURITY: Validate inputs before storing
        require(_buyer != address(0), "buyer=0");    // Prevent zero address
        require(_seller != address(0), "seller=0");  // Prevent zero address
        require(_amount > 0, "amount=0");            // Prevent free invoices

        // STORE: Save all invoice data to blockchain
        buyer = _buyer;                              // Store buyer address
        seller = _seller;                            // Store seller address
        itemName = _itemName;                        // Store item name
        amount = _amount;                            // Store price
        createdAt = block.timestamp;                 // Store current time (Unix timestamp)
        isPaid = false;                              // Initially unpaid
    }
    
    /**
     * @notice Mark this invoice as paid
     * @dev Called by buyer's smart account when payment is complete
     */
    function markAsPaid() external {
        // SECURITY: Only buyer can mark as paid
        require(msg.sender == buyer, "Only buyer");  // msg.sender = who called this function
        
        // LOGIC: Can't pay twice
        require(!isPaid, "Already paid");            // ! means NOT, so !isPaid = "not paid"
        
        // UPDATE: Change status to paid
        isPaid = true;                               // Set flag to true
        
        // LOG: Emit event for off-chain tracking
        emit InvoicePaid(msg.sender, block.timestamp); // Log who paid and when
    }
    
    /*
     * @notice Get all invoice details at once
     * @dev view = read-only, doesn't modify state, free to call
     * @return All invoice data as tuple
     */
    function getDetails() external view returns (
        address _buyer,              // Return buyer address
        address _seller,             // Return seller address
        string memory _itemName,     // Return item name (memory = temporary copy)
        uint256 _amount,             // Return price
        uint256 _createdAt,          // Return creation timestamp
        bool _isPaid                 // Return payment status
    ) {
        // RETURN: Send all state variables back to caller
        return (buyer, seller, itemName, amount, createdAt, isPaid);
    }
}