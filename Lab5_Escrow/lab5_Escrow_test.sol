// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "remix_tests.sol";
import "remix_accounts.sol";
import "./lab5_Escrow.sol";

contract TestEscrow {
    address acc1 = TestsAccounts.getAccount(1);
    address acc2 = TestsAccounts.getAccount(2);

    /// #value: 1000000000000000000
    function testDeposit() public payable {
        Escrow e = new Escrow{value: msg.value}(acc1, acc2);
        Assert.equal(e.getBalance(), msg.value, "Funds locked in contract");
        Assert.equal(e.buyer(), TestsAccounts.getAccount(0), "Buyer is creator");
        Assert.equal(e.seller(), acc1, "Seller set");
        Assert.equal(e.guarantor(), acc2, "Guarantor set");
        Assert.equal(e.isFinished(), false, "Deal active");
    }

    function testZeroDeposit() public {
        try new Escrow{value: 0}(acc1, acc2) {
            Assert.ok(false, "Zero deposit must revert");
        } catch {
            Assert.ok(true, "Zero deposit rejected");
        }
    }

    /// #value: 1000000000000000000
    function testReleaseByBuyer() public payable {
        Escrow e = new Escrow{value: msg.value}(acc1, acc2);
        e.releaseToSeller();
        Assert.equal(e.getBalance(), 0, "Contract empty");
        Assert.equal(e.isFinished(), true, "Deal closed");
    }

    /// #value: 1000000000000000000
    /// #sender: account-2
    function testRefundByGuarantor() public payable {
        Escrow e = new Escrow{value: msg.value}(acc1, acc2);
        e.refundToBuyer();
        Assert.equal(e.getBalance(), 0, "Contract empty");
        Assert.equal(e.isFinished(), true, "Deal closed");
    }

    /// #value: 1000000000000000000
    /// #sender: account-2
    function testGuarantorRelease() public payable {
        Escrow e = new Escrow{value: msg.value}(acc1, acc2);
        e.releaseToSeller();
        Assert.equal(e.isFinished(), true, "Guarantor resolved dispute");
    }

    /// #value: 1000000000000000000
    function testBuyerCannotRefund() public payable {
        Escrow e = new Escrow{value: msg.value}(acc1, acc2);
        try e.refundToBuyer() {
            Assert.ok(false, "Must revert");
        } catch Error(string memory r) {
            Assert.equal(r, "Only seller or guarantor can refund funds", "Wrong reason");
        }
    }

    /// #value: 1000000000000000000
    function testDoubleSpend() public payable {
        Escrow e = new Escrow{value: msg.value}(acc1, acc2);
        e.releaseToSeller();
        try e.releaseToSeller() {
            Assert.ok(false, "Second call must revert");
        } catch Error(string memory r) {
            Assert.equal(r, "Funds have already been transferred", "Wrong reason");
        }
    }
}