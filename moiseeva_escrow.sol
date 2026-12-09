// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;

contract Escrow{
    address public buyer;
    address public seller;
    address public guarantor;
    uint256 public amount;
    bool public isCompleted;

    event DealCreated(address buyer, address seller, address guarantor, uint256 amount);
    event FundsReleased(address seller, uint256 amount);
    event FundsRefunded(address buyer, uint256 amount);

    constructor(address _seller, address _guarantor) payable{
        require(msg.value > 0, unicode"Депозит должен быть больше 0");
        require(_seller != address(0) && _guarantor != address(0), unicode"Неверный адрес");
        require(_seller != msg.sender && _guarantor != msg.sender && _seller != _guarantor, unicode"Все три стороны должны быть разными людьми");

        buyer = msg.sender;
        seller = _seller;
        guarantor = _guarantor;
        amount = msg.value;
        emit DealCreated(buyer, seller, guarantor, amount);
    }

    function releaseToSeller() external{
        require(!isCompleted, unicode"Сделка уже завершена");
        require(msg.sender == buyer || msg.sender == guarantor, unicode"Функцию может вызвать только покупатель или гарант");

        isCompleted = true;
        uint256 payout = address(this).balance;

        (bool success, ) = seller.call{value: payout} ("");
        require(success, unicode"Передача продавцу не удалась");
        emit FundsRefunded(seller, payout);
    }

    function RefundsToBuyer() external{
        require(!isCompleted, unicode"Сделка уже завершена");
        require(msg.sender == seller || msg.sender == guarantor, unicode"Функцию может вызвать только продавец или гарант");

        isCompleted = true;
        uint256 payout = address(this).balance;

        (bool success, ) = buyer.call{value: payout} ("");
        require(success, unicode"Возврат покупателю не удался");
        emit FundsRefunded(buyer, payout);
    }

    function getBalance() external view returns(uint256){
        return address(this).balance;
    }
}