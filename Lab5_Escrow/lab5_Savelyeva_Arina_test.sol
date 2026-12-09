
// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "remix_tests.sol";
import "./lab5_Savelyeva_Arina.sol";

// Вспомогательный контракт для участников сделки
contract Participant {
    receive() external payable {}

    function release(Escrow escrow) public {
        escrow.releaseFunds();
    }

    function refund(Escrow escrow) public {
        escrow.refundBuyer();
    }
}

contract EscrowTest {
    receive() external payable {}

    // Создание новой сделки
    function createDeal() internal returns (
        Escrow, Participant, Participant
    ) {
        Participant seller = new Participant();
        Participant guarantor = new Participant();

        Escrow escrow = new Escrow{value: 1 wei}(
            payable(address(seller)),
            address(guarantor)
        );

        return (escrow, seller, guarantor);
    }

    // Тест 1. Внесение депозита
    /// #value: 1
    function testDeposit() public payable {
        (Escrow escrow, , ) = createDeal();

        Assert.equal(escrow.getBalance(), 1,
            "Incorrect deposit");

        Assert.equal(escrow.completed(), false,
            "Deal must be active");
    }

    // Тест 2. Перевод средств продавцу
    /// #value: 1
    function testRelease() public payable {
        (Escrow escrow, Participant seller, ) = createDeal();

        escrow.releaseFunds();

        Assert.equal(address(seller).balance, 1,
            "Seller must receive funds");

        Assert.equal(escrow.getBalance(), 0,
            "Balance must be zero");

        Assert.equal(escrow.completed(), true,
            "Deal must be completed");
    }

    // Тест 3. Возврат средств покупателю
    /// #value: 1
    function testRefund() public payable {
        (Escrow escrow, Participant seller, ) = createDeal();

        uint256 balanceBefore = address(this).balance;

        seller.refund(escrow);

        Assert.equal(address(this).balance, balanceBefore + 1,
            "Buyer must receive funds");

        Assert.equal(escrow.getBalance(), 0,
            "Balance must be zero");

        Assert.equal(escrow.completed(), true,
            "Deal must be completed");
    }

    // Тест 4. Решение гаранта в пользу продавца
    /// #value: 1
    function testGuarantorRelease() public payable {
        (Escrow escrow, Participant seller,
            Participant guarantor) = createDeal();

        guarantor.release(escrow);

        Assert.equal(address(seller).balance, 1,
            "Seller must receive funds");

        Assert.equal(escrow.getBalance(), 0,
            "Balance must be zero");

        Assert.equal(escrow.completed(), true,
            "Deal must be completed");
    }

    // Тест 5. Решение гаранта в пользу покупателя
    /// #value: 1
    function testGuarantorRefund() public payable {
        (Escrow escrow, , Participant guarantor) = createDeal();

        uint256 balanceBefore = address(this).balance;

        guarantor.refund(escrow);

        Assert.equal(address(this).balance, balanceBefore + 1,
            "Buyer must receive funds");

        Assert.equal(escrow.getBalance(), 0,
            "Balance must be zero");

        Assert.equal(escrow.completed(), true,
            "Deal must be completed");
    }

    // Тест 6. Защита от посторонних пользователей
    /// #value: 1
    function testUnauthorizedAccess() public payable {
        (Escrow escrow, , ) = createDeal();

        Participant outsider = new Participant();

        try outsider.release(escrow) {
            Assert.ok(false, "Access must be denied");
        } catch {
            Assert.ok(true, "Access denied correctly");
        }

        try outsider.refund(escrow) {
            Assert.ok(false, "Access must be denied");
        } catch {
            Assert.ok(true, "Access denied correctly");
        }

        Assert.equal(escrow.getBalance(), 1,
            "Funds must remain locked");
    }

    // Тест 7. Защита от повторного перевода
    /// #value: 1
    function testDoubleTransfer() public payable {
        (Escrow escrow, , ) = createDeal();

        escrow.releaseFunds();

        try escrow.releaseFunds() {
            Assert.ok(false, "Repeated transfer is forbidden");
        } catch {
            Assert.ok(true, "Repeated transfer blocked");
        }
    }
}
