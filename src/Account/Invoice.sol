// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import "@openzeppelin/contracts/proxy/utils/Initializable.sol";

contract Invoice is Initializable {
    
    address public buyer;
    address public seller;
    string public itemName;
    uint256 public amount;
    uint256 public createdAt;
    bool public isPaid;

    event InvoicePaid(address indexed payer, uint256 timestamp);
    
    /**
     * @notice Initialize clone (replaces constructor)
     * @dev Can only be called once per clone
     */
    function initialize(
        address _buyer,
        address _seller,
        string memory _itemName,
        uint256 _amount
    ) external initializer {
        require(_buyer != address(0), "buyer=0");
        require(_seller != address(0), "seller=0");
        require(_amount > 0, "amount=0");

        buyer = _buyer;
        seller = _seller;
        itemName = _itemName;
        amount = _amount;
        createdAt = block.timestamp;
        isPaid = false;
    }
    
    function markAsPaid() external {
        require(msg.sender == buyer, "Only buyer");
        require(!isPaid, "Already paid");
        
        isPaid = true;
        emit InvoicePaid(msg.sender, block.timestamp);
    }
    
    function getDetails() external view returns (
        address _buyer,
        address _seller,
        string memory _itemName,
        uint256 _amount,
        uint256 _createdAt,
        bool _isPaid
    ) {
        return (buyer, seller, itemName, amount, createdAt, isPaid);
    }
}