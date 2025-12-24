// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import "@openzeppelin/contracts/proxy/Clones.sol";
import "./SimpleAccount.sol";
import "lib/account-abstraction/contracts/interfaces/IEntryPoint.sol";

contract SimpleAccountFactory {
    using Clones for address;

    address public immutable accountImplementation;

    event AccountCreated(address indexed account, address indexed owner, uint256 salt);

    constructor(IEntryPoint entryPoint) {
        accountImplementation = address(new SimpleAccount(entryPoint));
    }

    function getAddress(address owner, uint256 salt) public view returns (address) {
        bytes32 actualSalt = keccak256(abi.encodePacked(owner, salt));
        return accountImplementation.predictDeterministicAddress(actualSalt, address(this));
    }

    function createAccount(address owner, uint256 salt) external returns (address account) {
        address predicted = getAddress(owner, salt);

        // ERC-4337 rule: do NOT revert if already deployed
        if (predicted.code.length > 0) {
            return predicted;
        }

        bytes32 actualSalt = keccak256(abi.encodePacked(owner, salt));
        account = accountImplementation.cloneDeterministic(actualSalt);

        SimpleAccount(payable(account)).initialize(owner);
        emit AccountCreated(account, owner, salt);

        return account;
    }
}