// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "remix_tests.sol";
import "remix_accounts.sol";
import "./Escrow.sol";

contract EscrowTest {
    Escrow escrow;
    address buyer;
    address seller;
    address arbiter;
    address stranger;

    receive() external payable {}

    function beforeAll() public {
        buyer = address(this);
        seller = TestsAccounts.getAccount(1);
        arbiter = TestsAccounts.getAccount(2);
        stranger = TestsAccounts.getAccount(3);
    }

    /// #value: 1000000000000000000
    function test1_DepositByBuyer() public payable {
        escrow = new Escrow{value: msg.value}(seller, arbiter);
        Assert.equal(escrow.getBalance(), 1 ether, "Balance should be 1 ether");
        Assert.equal(escrow.buyer(), buyer, "Buyer address mismatch");
        Assert.equal(escrow.seller(), seller, "Seller address mismatch");
        Assert.equal(escrow.arbiter(), arbiter, "Arbiter address mismatch");
    }

    function test2_ReleaseFundsByBuyer() public {
        uint256 sellerBalanceBefore = seller.balance;
        escrow.releaseFunds();
        Assert.equal(escrow.getBalance(), 0, "Contract balance should be 0");
        Assert.equal(seller.balance - sellerBalanceBefore, 1 ether, "Seller did not receive funds");
    }

    /// #value: 1000000000000000000
    function test3_PreventDoubleWithdrawal() public payable {
        Escrow escrowDouble = new Escrow{value: msg.value}(seller, arbiter);
        escrowDouble.releaseFunds();

        try escrowDouble.releaseFunds() {
            Assert.ok(false, "Second release should fail");
        } catch Error(string memory reason) {
            Assert.equal(reason, "Deal is already closed", "Wrong error message");
        }
    }

    /// #value: 1000000000000000000
    function test4_PreventUnauthorizedAccess() public payable {
        Escrow escrowAuth = new Escrow{value: msg.value}(seller, arbiter);

        (bool success, ) = address(escrowAuth).call(abi.encodeWithSignature("refundBuyer()"));
        Assert.equal(success, false, "Buyer should not be able to call refundBuyer");
    }

    /// #value: 1000000000000000000
    /// #sender: account-1
    function test5_RefundBySeller() public payable {
        Escrow escrowRefund = (new Escrow){value: msg.value}(seller, arbiter);
        uint256 creatorBalanceBefore = address(this).balance;

        escrowRefund.refundBuyer();
        Assert.equal(escrowRefund.getBalance(), 0, "Balance should be 0 after refund");
        Assert.equal(address(this).balance - creatorBalanceBefore, 1 ether, "Buyer did not receive refund");
    }

    /// #value: 1000000000000000000
    /// #sender: account-2
    function test6_DisputeResolutionByArbiter() public payable {
        Escrow escrowArbiter = (new Escrow){value: msg.value}(seller, arbiter);
        uint256 sellerBalanceBefore = seller.balance;

        escrowArbiter.releaseFunds();
        Assert.equal(seller.balance - sellerBalanceBefore, 1 ether, "Arbiter failed to release funds");
    }
}
