// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import "lib/account-abstraction/contracts/interfaces/IPaymaster.sol";
import "lib/account-abstraction/contracts/interfaces/IEntryPoint.sol";
import "lib/account-abstraction/contracts/core/UserOperationLib.sol";

interface IAccountExecute {
    function execute(address target, uint256 value, bytes calldata data) external;
}

interface IInvoiceFactory {
    function isInvoice(address) external view returns (bool);
}

contract Paymaster is IPaymaster {
    using UserOperationLib for PackedUserOperation;

    IEntryPoint public immutable entryPoint;
    address public owner;

    //  sponsor policy 
    address public immutable invoiceFactory; // allowed contract

    // Smart account outer call we expect: execute(target,value,data)
    bytes4 private constant EXECUTE_SELECTOR = IAccountExecute.execute.selector;

    // Allowed inner actions
    bytes4 private constant CREATE_INVOICE_SELECTOR = 
        bytes4(keccak256("createInvoice(address,string,uint256)"));

    bytes4 private constant MARK_AS_PAID_SELECTOR =
        bytes4(keccak256("markAsPaid()"));

    constructor(IEntryPoint _entryPoint, address _invoiceFactory) {
        require(address(_entryPoint) != address(0), "entryPoint=0");
        require(_invoiceFactory != address(0), "invoiceFactory=0");

        entryPoint = _entryPoint;
        invoiceFactory = _invoiceFactory;
        owner = msg.sender;
    }

    modifier onlyOwner() {
        require(msg.sender == owner, "Not owner");
        _;
    }

    function validatePaymasterUserOp(
        PackedUserOperation calldata userOp,
        bytes32,   // userOpHash (you'll use this later for backend-signatures)
        uint256    // maxCost (you'll use this later for budgeting)
    ) external override returns (bytes memory context, uint256 validationData) {
        require(msg.sender == address(entryPoint), "Not from EntryPoint");

        // Must call account.execute(...)
        bytes calldata cd = userOp.callData;
        require(cd.length >= 4, "callData short");

        bytes4 outerSelector;
        assembly {
            outerSelector := shr(224, calldataload(cd.offset))
        }
        require(outerSelector == EXECUTE_SELECTOR, "Not account.execute");

        // Decode execute(target,value,data)
        (address target, uint256 value, bytes memory innerData) =
            abi.decode(cd[4:], (address, uint256, bytes));

        // Don’t sponsor ETH transfers
        require(value == 0, "No value sponsored");

        // Inspect inner call selector
        require(innerData.length >= 4, "innerData short");
        bytes4 innerSelector;
        assembly {
            innerSelector := mload(add(innerData, 32))
        }

        // Allow only invoice actions

        // InvoiceFactory.createInvoice(...)
        if (target == invoiceFactory && innerSelector == CREATE_INVOICE_SELECTOR) {
            // Optional hardening:
            // Decode args and enforce limits
            // (address seller, string memory item, uint256 amount) =
            //     abi.decode(innerData[4:], (address, string, uint256));
            // require(amount <= SOME_LIMIT, "amount too high");

            return ("", 0);
        }

        // Invoice.markAsPaid() only if target is a real invoice from our factory
        if (innerSelector == MARK_AS_PAID_SELECTOR) {
            require(
                IInvoiceFactoryRegistry(invoiceFactory).isInvoice(target),
                "Not a factory invoice"
            );
            return ("", 0);
        }

        revert("Not sponsored");
    }

    function postOp(
        PostOpMode,
        bytes calldata,
        uint256,
        uint256
    ) external override {
        require(msg.sender == address(entryPoint), "Not from EntryPoint");
        // optional: accounting, quotas, analytics later
    }

    function addStake(uint32 unstakeDelaySec) external payable onlyOwner {
        entryPoint.addStake{value: msg.value}(unstakeDelaySec);
    }

    function unlockStake() external onlyOwner {
        entryPoint.unlockStake();
    }

    function withdrawStake(address payable withdrawAddress) external onlyOwner {
        entryPoint.withdrawStake(withdrawAddress);
    }

    function deposit() external payable {
        entryPoint.depositTo{value: msg.value}(address(this));
    }

    function withdrawTo(address payable withdrawAddress, uint256 amount) external onlyOwner {
        entryPoint.withdrawTo(withdrawAddress, amount);
    }

    function getDeposit() external view returns (uint256) {
        return entryPoint.balanceOf(address(this));
    }

    receive() external payable {}
}
