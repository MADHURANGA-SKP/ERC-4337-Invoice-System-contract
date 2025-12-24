// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import "@openzeppelin/contracts/utils/cryptography/ECDSA.sol";
import "@openzeppelin/contracts/utils/cryptography/MessageHashUtils.sol";
import "@openzeppelin/contracts/proxy/utils/Initializable.sol"; // Critical for clone-safe init
import "lib/account-abstraction/contracts/core/BaseAccount.sol";
import "lib/account-abstraction/contracts/interfaces/IEntryPoint.sol";
import "lib/account-abstraction/contracts/core/UserOperationLib.sol"; // If you use PackedUserOperation

contract SimpleAccount is BaseAccount, Initializable {
    using ECDSA for bytes32;
    using MessageHashUtils for bytes32;
    using UserOperationLib for PackedUserOperation;

    address public owner;
    IEntryPoint private immutable _entryPoint;

    event SimpleAccountInitialized(IEntryPoint indexed entryPoint, address indexed owner);

    // Constructor for implementation contract
    constructor(IEntryPoint anEntryPoint) {
        _entryPoint = anEntryPoint;
        _disableInitializers(); // Prevents initialization of implementation
    }

    // Initialize the cloned account (called by factory)
    function initialize(address anOwner) external initializer {
        require(anOwner != address(0), "Invalid owner");
        owner = anOwner;
        emit SimpleAccountInitialized(_entryPoint, anOwner);
    }

    // Required by BaseAccount: validate signature
    function _validateSignature(
        PackedUserOperation calldata userOp,
        bytes32 userOpHash
    ) internal override returns (uint256 validationData) {
        bytes32 ethSignedHash = userOpHash.toEthSignedMessageHash();
        address recovered = ECDSA.recover(ethSignedHash, userOp.signature);

        if (recovered != owner) {
            return SIG_VALIDATION_FAILED;
        }

        return 0; // success
    }

    // Return the EntryPoint
    function entryPoint() public view override returns (IEntryPoint) {
        return _entryPoint;
    }

    // Execute a transaction
    function execute(address dest, uint256 value, bytes calldata func) external override {
        _requireFromEntryPointOrOwner();
        _call(dest, value, func);
    }

    // Execute multiple transactions
    function executeBatch(
        address[] calldata dest,
        uint256[] calldata value,
        bytes[] calldata func
    ) external {
        _requireFromEntryPointOrOwner();
        require(dest.length == value.length && dest.length == func.length, "Length mismatch");
        for (uint256 i = 0; i < dest.length; i++) {
            _call(dest[i], value[i], func[i]);
        }
    }

    // Internal: only EntryPoint or owner can call
    function _requireFromEntryPointOrOwner() internal view {
        require(
            msg.sender == address(entryPoint()) || msg.sender == owner,
            "Only EntryPoint or owner"
        );
    }

    // Internal: low-level call
    function _call(address target, uint256 value, bytes memory data) internal {
        (bool success, bytes memory result) = target.call{value: value}(data);
        if (!success) {
            assembly {
                revert(add(result, 32), mload(result))
            }
        }
    }

    // Optional: check if initialized
    function isInitialized() external view returns (bool) {
        return owner != address(0);
    }

    // Allow receiving ETH
    receive() external payable {}
}