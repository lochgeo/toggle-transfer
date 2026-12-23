// SPDX-License-Identifier: GPL-3.0-only
pragma solidity ^0.8.24;

import "forge-std/Test.sol";
import {AccountRegistry2} from "../sol/accountRegistry2.sol";

contract AccountRegistry2Test is Test {
    AccountRegistry2 internal registry;
    address internal seller = makeAddr("seller");
    address internal other = makeAddr("other");

    string internal constant EMAIL = "buyer@example.com";
    string internal constant ACC_NUM = "ACC-123";

    function setUp() public {
        registry = new AccountRegistry2();
    }

    function testStoreAccount() public {
        vm.prank(seller);
        string memory result = registry.StoreAccount(seller, ACC_NUM, "Seller S");
        assertEq(result, "Account registered");
    }

    function testStoreAccountDuplicateDetected() public {
        vm.startPrank(seller);
        registry.StoreAccount(seller, ACC_NUM, "Seller S");
        string memory result = registry.StoreAccount(seller, ACC_NUM, "Seller S");
        vm.stopPrank();
        assertEq(result, "Account already registered");
    }

    function testStoreAccountOnlyBySeller() public {
        vm.prank(other);
        vm.expectRevert(bytes("only the seller can store accounts"));
        registry.StoreAccount(seller, ACC_NUM, "Seller S");
    }

    function testAuthorizeThenViewIsValid() public {
        vm.startPrank(seller);
        registry.StoreAccount(seller, ACC_NUM, "Seller S");
        string memory result = registry.Authorize(seller, EMAIL, ACC_NUM);
        vm.stopPrank();
        assertEq(result, "Buyer Authorised");

        assertEq(registry.ViewAccount(seller, EMAIL, ACC_NUM), "Valid account");
    }

    function testAuthorizeUnknownAccountRejected() public {
        vm.startPrank(seller);
        registry.StoreAccount(seller, ACC_NUM, "Seller S");
        string memory result = registry.Authorize(seller, EMAIL, "ACC-OTHER");
        vm.stopPrank();
        assertEq(result, "Buyer Not Authorised");
        // Nothing was stored, so there is no authorisation to find.
        assertEq(registry.ViewAccount(seller, EMAIL, "ACC-OTHER"), "No Authorisation");
    }

    function testAuthorizeWithNoAccounts() public {
        vm.prank(seller);
        string memory result = registry.Authorize(seller, EMAIL, ACC_NUM);
        assertEq(result, "No Accounts");
    }

    function testViewWithoutAuthorisation() public {
        assertEq(registry.ViewAccount(seller, EMAIL, ACC_NUM), "No Authorisation");
    }

    function testWrongEmailIsNotValid() public {
        vm.startPrank(seller);
        registry.StoreAccount(seller, ACC_NUM, "Seller S");
        registry.Authorize(seller, EMAIL, ACC_NUM);
        vm.stopPrank();

        assertEq(registry.ViewAccount(seller, "mallory@example.com", ACC_NUM), "Account not Valid");
    }

    function testRevokeMakesViewInvalid() public {
        vm.startPrank(seller);
        registry.StoreAccount(seller, ACC_NUM, "Seller S");
        registry.Authorize(seller, EMAIL, ACC_NUM);
        string memory result = registry.Revoke(seller, EMAIL, ACC_NUM);
        vm.stopPrank();

        assertEq(result, "Authorization revoked");
        assertEq(registry.ViewAccount(seller, EMAIL, ACC_NUM), "Account not Valid");
    }

    function testRevokeUnknownAuthorisation() public {
        vm.prank(seller);
        string memory result = registry.Revoke(seller, EMAIL, ACC_NUM);
        assertEq(result, "No Authorisation to be revoked");
    }

    function testRevokeOnlyBySeller() public {
        vm.prank(other);
        vm.expectRevert(bytes("only the seller can revoke"));
        registry.Revoke(seller, EMAIL, ACC_NUM);
    }
}
