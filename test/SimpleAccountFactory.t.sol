// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import "forge-std/Test.sol";
import "../src/Account/SimpleAccountFactory.sol";
import "../src/Account/SimpleAccount.sol";
import "lib/account-abstraction/contracts/interfaces/IEntryPoint.sol";

contract SimpleAccountFactoryTest is Test {
    
    // Contracts under test
    SimpleAccountFactory public factory;
    IEntryPoint public entryPoint;
    
    // Test addresses
    address public owner1 = address(0x1);
    address public owner2 = address(0x2);
    address public attacker = address(0x999);
    
    // Use mock EntryPoint for testing
    address public constant ENTRY_POINT = 0x0000000071727De22E5E9d8BAf0edAc6f37da032;
    
    function setUp() public {
        // Deploy mock EntryPoint or use existing one
        entryPoint = IEntryPoint(ENTRY_POINT);
        
        // Deploy the factory
        factory = new SimpleAccountFactory(entryPoint);
        
        console.log("Factory deployed at:", address(factory));
        console.log("Implementation at:", factory.accountImplementation());
    }
    
    // Factory Deployment

    function testFactoryDeployment() public view {
        // Verify factory was deployed correctly
        assertTrue(address(factory) != address(0), "Factory not deployed");
        
        // Verify implementation exists
        address implementation = factory.accountImplementation();
        assertTrue(implementation != address(0), "Implementation not deployed");
        
        // Verify implementation code exists
        uint256 codeSize;
        assembly {
            codeSize := extcodesize(implementation)
        }
        assertTrue(codeSize > 0, "Implementation has no code");
    }
    
    // Create Account (First Time)
    
    function testCreateAccount() public {
        // Create account for owner1 with salt 0
        vm.prank(owner1);
        address accountAddress = factory.createAccount(owner1, 0);
        
        // Verify account was created
        assertTrue(accountAddress != address(0), "Account not created");
        
        // Verify account has code (is a contract)
        uint256 codeSize;
        assembly {
            codeSize := extcodesize(accountAddress)
        }
        assertTrue(codeSize > 0, "Account has no code");
        
        // Verify account is initialized with correct owner
        SimpleAccount account = SimpleAccount(payable(accountAddress));
        assertEq(account.owner(), owner1, "Wrong owner");
    }
    
    // Get Address (Counterfactual)
    
    function testGetAddress() public view {
        // Get counterfactual address before deployment
        address predictedAddress = factory.getAddress(owner1, 0);
        
        // Verify address is not zero
        assertTrue(predictedAddress != address(0), "Predicted address is zero");
        
        // Address should not have code yet (not deployed)
        uint256 codeSize;
        assembly {
            codeSize := extcodesize(predictedAddress)
        }
        assertEq(codeSize, 0, "Address should not have code yet");
    }
    
    // Create Account Matches Predicted Address
    
    function testCreateAccountMatchesPredictedAddress() public {
        // Get predicted address
        address predictedAddress = factory.getAddress(owner1, 0);
        
        // Create account
        address actualAddress = factory.createAccount(owner1, 0);
        
        // Verify they match
        assertEq(actualAddress, predictedAddress, "Addresses don't match");
    }
    
    // Create Account Twice (Idempotent)
    
    function testCreateAccountTwiceReturnsSameAddress() public {
        // Create account first time
        address firstAddress = factory.createAccount(owner1, 0);
        
        // Create account second time with same parameters
        address secondAddress = factory.createAccount(owner1, 0);
        
        // Should return the same address (idempotent)
        assertEq(firstAddress, secondAddress, "Addresses should be identical");
        
        // Account should still be initialized correctly
        SimpleAccount account = SimpleAccount(payable(firstAddress));
        assertEq(account.owner(), owner1, "Owner should still be correct");
    }
    
    // Different Salts Create Different Accounts
    
    function testDifferentSaltsCreateDifferentAccounts() public {
        // Create two accounts for same owner with different salts
        address account1 = factory.createAccount(owner1, 0);
        address account2 = factory.createAccount(owner1, 1);
        
        // Verify they are different
        assertTrue(account1 != account2, "Accounts should be different");
        
        // Both should have same owner
        assertEq(SimpleAccount(payable(account1)).owner(), owner1);
        assertEq(SimpleAccount(payable(account2)).owner(), owner1);
    }
    
    // Different Owners Create Different Accounts
    
    function testDifferentOwnersCreateDifferentAccounts() public {
        // Create accounts for different owners with same salt
        address account1 = factory.createAccount(owner1, 0);
        address account2 = factory.createAccount(owner2, 0);
        
        // Verify they are different
        assertTrue(account1 != account2, "Accounts should be different");
        
        // Verify each has correct owner
        assertEq(SimpleAccount(payable(account1)).owner(), owner1);
        assertEq(SimpleAccount(payable(account2)).owner(), owner2);
    }
    
    // Account Can Execute Transactions
    
    function testAccountCanExecute() public {
        // Create account
        address accountAddress = factory.createAccount(owner1, 0);
        SimpleAccount account = SimpleAccount(payable(accountAddress));
        
        // Fund the account
        vm.deal(accountAddress, 1 ether);
        
        // Prepare transaction: send 0.1 ETH to owner2
        address target = owner2;
        uint256 value = 0.1 ether;
        bytes memory data = "";
        
        // Execute as owner
        vm.prank(owner1);
        account.execute(target, value, data);
        
        // Verify ETH was sent
        assertEq(owner2.balance, 0.1 ether, "ETH not sent");
    }
    
    // Only Owner Can Execute
    
    function testOnlyOwnerCanExecute() public {
        // Create account
        address accountAddress = factory.createAccount(owner1, 0);
        SimpleAccount account = SimpleAccount(payable(accountAddress));
        
        // Fund the account
        vm.deal(accountAddress, 1 ether);
        
        // Try to execute as attacker
        vm.prank(attacker);
        vm.expectRevert("Only EntryPoint or owner");
        account.execute(owner2, 0.1 ether, "");
    }
    
    // Account Cannot Be Re-Initialized
    
    function testAccountCannotBeReInitialized() public {
        // Create account
        address accountAddress = factory.createAccount(owner1, 0);
        SimpleAccount account = SimpleAccount(payable(accountAddress));
        
        // Try to re-initialize with different owner
        vm.expectRevert("Already initialized");
        account.initialize(owner2);
    }
    
    // Multiple Accounts for Same Owner
    
    function testMultipleAccountsForSameOwner() public {
        // Create 5 accounts for owner1 with different salts
        address[] memory accounts = new address[](5);
        
        for (uint256 i = 0; i < 5; i++) {
            accounts[i] = factory.createAccount(owner1, i);
            
            // Verify each is unique
            for (uint256 j = 0; j < i; j++) {
                assertTrue(accounts[i] != accounts[j], "Duplicate account");
            }
            
            // Verify owner is correct
            assertEq(SimpleAccount(payable(accounts[i])).owner(), owner1);
        }
    }
    
    // Gas Efficiency (Approximate)
    
    function testGasEfficiency() public {
        // Measure gas for first deployment
        uint256 gasBefore = gasleft();
        address account1 = factory.createAccount(owner1, 0);
        uint256 gasUsed1 = gasBefore - gasleft();
        
        console.log("Gas for first deployment:", gasUsed1);
        
        // Measure gas for second call (should be much cheaper)
        gasBefore = gasleft();
        address account2 = factory.createAccount(owner1, 0);
        uint256 gasUsed2 = gasBefore - gasleft();
        
        console.log("Gas for second call:", gasUsed2);
        
        // Second call should use significantly less gas
        assertTrue(gasUsed2 < gasUsed1 / 2, "Second call not efficient");
        
        // Addresses should match
        assertEq(account1, account2);
    }
    
    // Account Can Receive ETH
    
    function testAccountCanReceiveETH() public {
        // Create account
        address accountAddress = factory.createAccount(owner1, 0);
        
        // Send ETH to account
        vm.deal(address(this), 1 ether);
        (bool success,) = accountAddress.call{value: 1 ether}("");
        
        // Verify ETH was received
        assertTrue(success, "ETH transfer failed");
        assertEq(accountAddress.balance, 1 ether, "Wrong balance");
    }
    
    // Deterministic Address Across Chains
    
    function testDeterministicAddressAcrossChains() public {
        // Get address on "chain 1"
        address addr1 = factory.getAddress(owner1, 42);
        
        // Deploy new factory (simulating different chain)
        SimpleAccountFactory factory2 = new SimpleAccountFactory(entryPoint);
        
        // Get address on "chain 2" with same parameters
        address addr2 = factory2.getAddress(owner1, 42);
        
        // Addresses should be the same (deterministic)
        assertEq(addr1, addr2, "Addresses not deterministic");
    }
    
    // Factory Emits Event on Creation
    
    function testFactoryEmitsEventOnCreation() public {
        // Expect AccountCreated event
        vm.expectEmit(true, true, false, true);
        emit SimpleAccountFactory.AccountCreated(
            factory.getAddress(owner1, 0),
            owner1,
            0
        );
        
        // Create account
        factory.createAccount(owner1, 0);
    }
    
    // Random Owners and Salts
    
    function testFuzz_CreateAccountRandomInputs(address randomOwner, uint256 randomSalt) public {
        // Skip zero address
        vm.assume(randomOwner != address(0));
        
        // Create account
        address accountAddress = factory.createAccount(randomOwner, randomSalt);
        
        // Verify account exists and is initialized
        assertTrue(accountAddress != address(0), "Account not created");
        
        SimpleAccount account = SimpleAccount(payable(accountAddress));
        assertEq(account.owner(), randomOwner, "Wrong owner");
    }
}