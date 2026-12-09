// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;

import "./moiseeva_escrow.sol";

contract TestActor {
    receive() external payable {}

    function createEscrow(address _seller, address _guarantor) external payable returns (Escrow) {
        return new Escrow{value: msg.value}(_seller, _guarantor);
    }

    function callRelease(Escrow _escrow) external {
        _escrow.releaseToSeller();
    }

    function callRefund(Escrow _escrow) external {
        _escrow.RefundsToBuyer();
    }
}

contract EscrowTest {
    constructor() payable {}

    function test1_BuyerDeposit() external returns (bool) {
        TestActor buyer = new TestActor();
        TestActor seller = new TestActor();
        TestActor guarantor = new TestActor();

        uint256 depositAmount = 0.1 ether;
        require(address(this).balance >= depositAmount, unicode"Отправьте ETH при запуске EscrowTest");

        Escrow escrow = buyer.createEscrow{value: depositAmount}(address(seller), address(guarantor));

        require(escrow.buyer() == address(buyer), unicode"Неверный покупатель");
        require(escrow.seller() == address(seller), unicode"Неверный продавец");
        require(escrow.guarantor() == address(guarantor), unicode"Неверный гарант");
        require(escrow.getBalance() == depositAmount, unicode"Неверный баланс контракта");
        require(escrow.isCompleted() == false, unicode"Сделка еще не должна быть завершена");

        return true;
    }

    function test2_ReleaseToSeller() external returns (bool) {
        TestActor buyer = new TestActor();
        TestActor seller = new TestActor();
        TestActor guarantor = new TestActor();

        uint256 depositAmount = 0.1 ether;
        require(address(this).balance >= depositAmount, unicode"Отправьте ETH при запуске EscrowTest");

        Escrow escrow = buyer.createEscrow{value: depositAmount}(address(seller), address(guarantor));
        uint256 sellerBalanceBefore = address(seller).balance;

        buyer.callRelease(escrow);

        require(address(seller).balance == sellerBalanceBefore + depositAmount, unicode"Продавец не получил ETH");
        require(escrow.getBalance() == 0, unicode"Баланс контракта должен быть равен 0");
        require(escrow.isCompleted() == true, unicode"Сделка должна быть завершена");

        try buyer.callRelease(escrow) {
            revert(unicode"Повторный перевод средств должен отклониться");
        } catch {
        }

        return true;
    }

    function test3_RefundToBuyer() external returns (bool) {
        TestActor buyer = new TestActor();
        TestActor seller = new TestActor();
        TestActor guarantor = new TestActor();

        uint256 depositAmount = 0.1 ether;
        require(address(this).balance >= depositAmount, unicode"Отправьте ETH при запуске EscrowTest");

        Escrow escrow = buyer.createEscrow{value: depositAmount}(address(seller), address(guarantor));

        try buyer.callRefund(escrow) {
            revert(unicode"Покупатель не может вернуть деньги сам себе");
        } catch {}

        uint256 buyerBalanceBefore = address(buyer).balance;

        seller.callRefund(escrow);

        require(address(buyer).balance == buyerBalanceBefore + depositAmount, unicode"Покупатель не получил возврат средств");
        require(escrow.getBalance() == 0, unicode"Баланс контракта должен быть равен 0");
        require(escrow.isCompleted() == true, unicode"Сделка должна быть завершена");

        return true;
    }

    function test4_guarantorResolution() external returns (bool) {
        TestActor buyer = new TestActor();
        TestActor seller = new TestActor();
        TestActor guarantor = new TestActor();
        TestActor stranger = new TestActor();

        uint256 depositAmount = 0.1 ether;
        require(address(this).balance >= depositAmount * 2, unicode"Отправьте ETH при запуске EscrowTest");

        Escrow escrowA = buyer.createEscrow{value: depositAmount}(address(seller), address(guarantor));

        try stranger.callRelease(escrowA) {
            revert(unicode"Посторонний не может перевести средства продавцу");
        } catch {}

        try stranger.callRefund(escrowA) {
            revert(unicode"Посторонний не может вернуть средства покупателю");
        } catch {}

        uint256 sellerBefore = address(seller).balance;
        guarantor.callRelease(escrowA);
        require(address(seller).balance == sellerBefore + depositAmount, unicode"Ошибка перевода средств продавцу через гаранта");

        Escrow escrowB = buyer.createEscrow{value: depositAmount}(address(seller), address(guarantor));
        uint256 buyerBefore = address(buyer).balance;
        guarantor.callRefund(escrowB);
        require(address(buyer).balance == buyerBefore + depositAmount, unicode"Ошибка возврата средств покупателю через гаранта");

        return true;
    }
}