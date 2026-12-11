// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "remix_tests.sol";
import "remix_accounts.sol";
import "./Escrow.sol";

contract EscrowTest {
    Escrow internal escrow;
    address internal buyer;
    address internal seller;
    address internal arbiter;
    address internal stranger;

    // Позволяет контракту EscrowTest принимать ETH при возврате средств buyer == address(this)
    receive() external payable {}

    function beforeAll() public {
        buyer = address(this);
        seller = TestsAccounts.getAccount(1);
        arbiter = TestsAccounts.getAccount(2);
        stranger = TestsAccounts.getAccount(3);
    }

    // Сценарий 1: Депозит средств покупателем при создании контракта
    /// #value: 1000000000000000000
    function test1_DepositByBuyer() public payable {
        escrow = new Escrow{value: msg.value}(seller, arbiter);

        Assert.equal(escrow.getBalance(), 1 ether, "Balance should be 1 ether");
        Assert.equal(escrow.buyer(), buyer, "Buyer address mismatch");
        Assert.equal(escrow.seller(), seller, "Seller address mismatch");
        Assert.equal(escrow.arbiter(), arbiter, "Arbiter address mismatch");
        Assert.equal(uint256(escrow.state()), uint256(Escrow.State.Locked), "State should be Locked");
    }

    // Сценарий 2: Успешный перевод средств продавцу (вызывает покупатель)
    function test2_ReleaseToSellerByBuyer() public {
        uint256 sellerBalanceBefore = seller.balance;

        escrow.releaseToSeller();

        Assert.equal(escrow.getBalance(), 0, "Contract balance should be 0");
        Assert.equal(seller.balance - sellerBalanceBefore, 1 ether, "Seller did not receive funds");
        Assert.equal(uint256(escrow.state()), uint256(Escrow.State.Completed), "State should be Completed");
    }

    // Проверка запрета повторного перевода после завершения сделки
    /// #value: 1000000000000000000
    function test3_PreventDoubleWithdrawal() public payable {
        Escrow escrowDouble = new Escrow{value: msg.value}(seller, arbiter);
        escrowDouble.releaseToSeller();

        // Для кастомных ошибок (error DealAlreadySettled()) в try/catch используется catch (bytes memory)
        try escrowDouble.releaseToSeller() {
            Assert.ok(false, "Second release should fail");
        } catch (bytes memory) {
            Assert.equal(escrowDouble.getBalance(), 0, "Balance should remain 0");
            Assert.equal(uint256(escrowDouble.state()), uint256(Escrow.State.Completed), "State should stay Completed");
        }
    }

    // Проверка защиты от несанкционированного вызова (чужой адрес и неподходящая роль)
    /// #value: 1000000000000000000
    function test4_PreventUnauthorizedAccess() public payable {
        Escrow escrowAuth = new Escrow{value: msg.value}(seller, arbiter);

        // Покупатель (address(this)) не может сам вызвать refundToBuyer()
        (bool buyerRefundOk, ) = address(escrowAuth).call(abi.encodeWithSignature("refundToBuyer()"));
        Assert.equal(buyerRefundOk, false, "Buyer should not be able to call refundToBuyer");

        // Сторонний адрес (stranger / account-3) не может вызвать ни одну из функций перевода
        (bool strangerReleaseOk, ) = address(escrowAuth).call(abi.encodeWithSignature("releaseToSeller()"));
        Assert.equal(strangerReleaseOk, false, "Stranger should not be able to call releaseToSeller");

        (bool strangerRefundOk, ) = address(escrowAuth).call(abi.encodeWithSignature("refundToBuyer()"));
        Assert.equal(strangerRefundOk, false, "Stranger should not be able to call refundToBuyer");

        Assert.equal(escrowAuth.getBalance(), 1 ether, "Balance should stay locked");
    }

    // Сценарий 3: Возврат средств покупателю продавцом
    /// #value: 1000000000000000000
    /// #sender: account-1
    function test5_RefundBySeller() public payable {
        // При #sender: account-1 создателем контракта (buyer) становится TestsAccounts.getAccount(1)
        address currentBuyer = TestsAccounts.getAccount(1);
        uint256 buyerBalanceBefore = currentBuyer.balance;

        Escrow escrowRefund = (new Escrow){value: msg.value}(seller, arbiter);
        escrowRefund.refundToBuyer();

        Assert.equal(escrowRefund.getBalance(), 0, "Balance should be 0 after refund");
        Assert.equal(currentBuyer.balance - buyerBalanceBefore, 1 ether, "Buyer did not receive refund");
        Assert.equal(uint256(escrowRefund.state()), uint256(Escrow.State.Refunded), "State should be Refunded");
    }

    // Сценарий 4: Решение спора гарантом (account-2 переводит средства продавцу)
    /// #value: 1000000000000000000
    /// #sender: account-2
    function test6_DisputeResolutionByArbiter() public payable {
        uint256 sellerBalanceBefore = seller.balance;

        Escrow escrowArbiter = (new Escrow){value: msg.value}(seller, arbiter);
        escrowArbiter.releaseToSeller();

        Assert.equal(escrowArbiter.getBalance(), 0, "Balance should be 0 after arbiter resolution");
        Assert.equal(seller.balance - sellerBalanceBefore, 1 ether, "Arbiter failed to release funds");
        Assert.equal(uint256(escrowArbiter.state()), uint256(Escrow.State.Completed), "State should be Completed");
    }
}