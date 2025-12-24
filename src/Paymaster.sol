// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import "lib/account-abstraction/contracts/interfaces/IPaymaster.sol";
import "lib/account-abstraction/contracts/interfaces/IEntryPoint.sol";
import "lib/account-abstraction/contracts/core/UserOperationLib.sol";

/**
 * @title Paymaster - Sponsors gas fees for users (makes transactions gasless)
 * @notice This paymaster approves ALL transactions (no conditions)
 * @dev Implements IPaymaster interface for ERC-4337 compatibility
 */
contract Paymaster is IPaymaster {
    
    // using X for Y = attach library functions to type Y
    // PackedUserOperation can now use UserOperationLib functions
    using UserOperationLib for PackedUserOperation;

    IEntryPoint public immutable entryPoint;  // EntryPoint this paymaster works with
    address public owner;                      // Owner can withdraw funds

    /**
     * @notice Constructor - set EntryPoint and owner
     * @param _entryPoint The ERC-4337 EntryPoint address
     * 
     * msg.sender = whoever deploys this contract (becomes owner)
     */
    constructor(IEntryPoint _entryPoint) {
        entryPoint = _entryPoint;
        owner = msg.sender;  // Deployer becomes owner
    }

    /**
     * @notice Modifier - restrict function to owner only
     * @dev modifier = reusable code that runs before function
     * 
     * _ = placeholder where function body executes
     * 
     * Example:
     * function withdraw() external onlyOwner {  // ← modifier applied
     *   // This only runs if msg.sender == owner
     * }
     */
    modifier onlyOwner() {
        require(msg.sender == owner, "Not owner");
        _;  // Function body executes here
    }

    /**
     * @notice Validate if paymaster will sponsor this UserOperation
     * @dev Called by EntryPoint BEFORE executing transaction
     * 
     * @param userOp The UserOperation to potentially sponsor
     * @param userOpHash Hash of the UserOperation
     * @param maxCost Maximum gas cost this UserOp could consume
     * @return context Data passed to postOp (empty in our case)
     * @return validationData 0 = approve, 1 = reject
     * 
     * VALIDATION FLOW:
     * 1. EntryPoint receives UserOp with paymasterAndData
     * 2. EntryPoint calls this function
     * 3. If return 0 → EntryPoint uses paymaster's deposit for gas
     * 4. If return 1 → EntryPoint rejects UserOp
     * 
     * THIS PAYMASTER:
     * - Always returns 0 (approves everything)
     * - No conditions or restrictions
     * - Anyone can get gasless transactions
     * 
     * PRODUCTION PAYMASTER MIGHT:
     * - Check user whitelist
     * - Verify spending limits
     * - Validate UserOp type
     * - Require signature from paymaster
     */
    function validatePaymasterUserOp(
        PackedUserOperation calldata userOp,  // The operation to sponsor
        bytes32 userOpHash,                   // Hash of the operation (unused here)
        uint256 maxCost                       // Maximum gas cost (unused here)
    ) external override returns (bytes memory context, uint256 validationData) {
        
        // Security: Only EntryPoint can call this
        require(msg.sender == address(entryPoint), "Not from EntryPoint");
        
        // Always approve - return empty context and 0 (success)
        // "" = empty bytes (no context needed)
        // 0 = SIG_VALIDATION_SUCCESS (approve sponsorship)
        return ("", 0);
    }

    /**
     * @notice Called after UserOperation is executed
     * @dev Used for accounting, logging, or cleanup
     * 
     * @param mode Whether operation succeeded, reverted, or postOp reverted
     * @param context Data from validatePaymasterUserOp (empty in our case)
     * @param actualGasCost Actual gas used in wei
     * @param actualUserOpFeePerGas Gas price that was used
     * 
     * PostOpMode enum:
     * - opSucceeded: UserOp executed successfully
     * - opReverted: UserOp execution failed
     * - postOpReverted: This postOp function itself reverted
     * 
     * USE CASES:
     * - Track how much gas was spent per user
     * - Implement spending limits
     * - Charge user in tokens instead of ETH
     * - Log analytics data
     * 
     * THIS PAYMASTER:
     * - Does nothing (simple sponsorship)
     * - No accounting or tracking
     */
    function postOp(
        PostOpMode mode,                  // Operation result status
        bytes calldata context,           // Data from validation (unused)
        uint256 actualGasCost,           // Actual gas cost in wei (unused)
        uint256 actualUserOpFeePerGas    // Gas price used (unused)
    ) external override {
        
        // Security: Only EntryPoint can call this
        require(msg.sender == address(entryPoint), "Not from EntryPoint");
        
        // Do nothing - simple sponsorship with no accounting
    }

    /**
     * @notice Add stake to EntryPoint (required for paymaster security)
     * @dev Stake prevents sybil attacks and ensures paymaster reliability
     * 
     * @param unstakeDelaySec How long until stake can be withdrawn
     * 
     * STAKING EXPLAINED:
     * - Paymasters must stake ETH in EntryPoint
     * - Stake = security deposit (like a bond)
     * - If paymaster misbehaves, stake can be slashed
     * - Prevents spam or malicious paymasters
     * 
     * {value: msg.value} = send ETH with function call
     * payable = function can receive ETH
     */
    function addStake(uint32 unstakeDelaySec) external payable onlyOwner {
        entryPoint.addStake{value: msg.value}(unstakeDelaySec);
    }

    /**
     * @notice Start unstaking process (must wait delay period)
     * @dev Two-step withdrawal: unlock, then wait, then withdraw
     * 
     * WHY DELAY?
     * - Gives time to detect misbehavior
     * - Can't rug pull immediately
     * - Similar to validator unstaking in PoS
     */
    function unlockStake() external onlyOwner {
        entryPoint.unlockStake();
    }

    /**
     * @notice Withdraw stake after delay period
     * @param withdrawAddress Where to send the stake ETH
     * 
     * Must call unlockStake() first, then wait unstakeDelaySec
     */
    function withdrawStake(address payable withdrawAddress) external onlyOwner {
        entryPoint.withdrawStake(withdrawAddress);
    }

    /**
     * @notice Deposit ETH to EntryPoint for gas sponsorship
     * @dev This is the ETH used to pay for users' gas fees
     * 
     * DEPOSIT vs STAKE:
     * - Deposit: Used to pay gas for UserOperations
     * - Stake: Security deposit (locked, not used for gas)
     * 
     * {value: msg.value} = send received ETH to EntryPoint
     * address(this) = this Paymaster contract address
     * 
     * USAGE:
     * 1. Owner sends ETH to this function
     * 2. ETH forwarded to EntryPoint
     * 3. EntryPoint tracks balance for this paymaster
     * 4. EntryPoint deducts from balance when sponsoring gas
     */
    function deposit() external payable {
        entryPoint.depositTo{value: msg.value}(address(this));
    }

    /**
     * @notice Withdraw deposited funds from EntryPoint
     * @param withdrawAddress Where to send the withdrawn ETH
     * @param amount How much to withdraw (in wei)
     * 
     * Can only withdraw deposit, not stake
     */
    function withdrawTo(address payable withdrawAddress, uint256 amount) external onlyOwner {
        entryPoint.withdrawTo(withdrawAddress, amount);
    }

    /**
     * @notice Check how much deposit is available for gas sponsorship
     * @return uint256 Balance in wei
     * 
     * view = read-only, doesn't modify state, free to call
     */
    function getDeposit() external view returns (uint256) {
        return entryPoint.balanceOf(address(this));
    }

    /**
     * @notice Allow contract to receive ETH directly
     * @dev receive() called when ETH sent with no function data
     * 
     * Without this, sending ETH to contract would fail
     * Can send ETH then call deposit() separately
     */
    receive() external payable {}
}
