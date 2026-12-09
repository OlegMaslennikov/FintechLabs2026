// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "./escrow.sol";

contract Actor {
    function callNoValue(address target, bytes calldata data)
        external
        returns (bool ok, bytes memory ret)
    {
        (ok, ret) = target.call(data);
    }

    function callWithValue(address target, bytes calldata data)
        external
        payable
        returns (bool ok, bytes memory ret)
    {
        (ok, ret) = target.call{value: msg.value}(data);
    }

    function tryCreate(bytes calldata bytecode, uint256 value)
        external
        returns (bool ok, address deployed)
    {
        bytes memory code = bytecode;
        assembly {
            deployed := create(value, add(code, 0x20), mload(code))
            ok := iszero(iszero(deployed))
        }
    }

    function create(bytes calldata bytecode, uint256 value)
        external
        returns (Escrow escrow)
    {
        bytes memory code = bytecode;
        address deployed;
        assembly {
            deployed := create(value, add(code, 0x20), mload(code))
        }
        require(deployed != address(0), "CREATE failed");
        escrow = Escrow(payable(deployed));
    }

    receive() external payable {}
}

contract EscrowTest {
    event TestPassed(string name);
    event TestFailed(string name, string reason);

    Actor buyer;
    Actor seller;
    Actor arbiter;
    Actor stranger;
    Escrow escrow;

    function _check(bool condition, string memory name) internal {
        if (condition) emit TestPassed(name);
        else emit TestFailed(name, "condition failed");
    }

    function _fund(Actor actor, uint256 value) internal {
        (bool ok, ) = address(actor).call{value: value}("");
        require(ok, "fund failed");
    }

    function _bytecode() internal view returns (bytes memory) {
        return abi.encodePacked(
            type(Escrow).creationCode,
            abi.encode(payable(address(seller)), address(arbiter))
        );
    }

    function _setup() internal {
        buyer = new Actor();
        seller = new Actor();
        arbiter = new Actor();
        stranger = new Actor();
        _fund(buyer, 2 ether);
        escrow = buyer.create(_bytecode(), 1 ether);
    }

    function _release(Actor actor) internal returns (bool) {
        (bool ok, ) = actor.callNoValue(
            address(escrow),
            abi.encodeCall(Escrow.releaseFunds, ())
        );
        return ok;
    }

    function _refund(Actor actor) internal returns (bool) {
        (bool ok, ) = actor.callNoValue(
            address(escrow),
            abi.encodeCall(Escrow.refundBuyer, ())
        );
        return ok;
    }

    function _readBalance(Actor actor) internal returns (bool, uint256) {
        (bool ok, bytes memory ret) = actor.callNoValue(
            address(escrow),
            abi.encodeCall(Escrow.getBalance, ())
        );
        return (ok, ok ? abi.decode(ret, (uint256)) : 0);
    }

    function _readStatus(Actor actor) internal returns (bool, bool) {
        (bool ok, bytes memory ret) = actor.callNoValue(
            address(escrow),
            abi.encodeCall(Escrow.getDealStatus, ())
        );
        return (ok, ok ? abi.decode(ret, (bool)) : false);
    }

    function runAllTests() external {
        test_Deposit();
        test_DeployNoFunds();
        test_DirectPayment();
        test_Release();
        test_Refund();
        test_AccessDenied();
        test_CannotTwice();
        test_BalanceAndStatus();
    }

    function test_Deposit() public {
        _setup();
        _check(escrow.amount() == 1 ether, "Deposit: amount");
        _check(address(escrow.buyer()) == address(buyer), "Deposit: buyer");
        _check(address(escrow.seller()) == address(seller), "Deposit: seller");
        _check(escrow.arbiter() == address(arbiter), "Deposit: arbiter");
        _check(address(escrow).balance == 1 ether, "Deposit: balance");
        _check(!escrow.isFundsReleased(), "Deposit: status false");
    }

    function test_DeployNoFunds() public {
        seller = new Actor();
        arbiter = new Actor();
        buyer = new Actor();
        (bool ok, ) = buyer.tryCreate(_bytecode(), 0);
        _check(!ok, "DeployNoFunds: revert");
    }

    function test_DirectPayment() public {
        _setup();
        (bool ok, ) = buyer.callWithValue{value: 1 ether}(address(escrow), "");
        _check(!ok, "DirectPayment: revert");
    }

    function test_Release() public {
        _setup();
        uint256 sellerBefore = address(seller).balance;
        _check(_release(buyer), "Release: buyer ok");
        _check(address(seller).balance - sellerBefore == 1 ether, "Release: seller received");
        _check(escrow.isFundsReleased(), "Release: status true");
        _check(address(escrow).balance == 0, "Release: contract empty");

        _setup();
        _check(_release(arbiter), "Release: arbiter ok");
    }

    function test_Refund() public {
        _setup();
        uint256 buyerBefore = address(buyer).balance;
        _check(_refund(seller), "Refund: seller ok");
        _check(address(buyer).balance - buyerBefore == 1 ether, "Refund: buyer received");
        _check(escrow.isFundsReleased(), "Refund: status true");

        _setup();
        _check(_refund(arbiter), "Refund: arbiter ok");
    }

    function test_AccessDenied() public {
        _setup();
        _check(!_release(seller), "Access: seller cannot release");
        _check(!_release(stranger), "Access: stranger cannot release");
        _check(!_refund(buyer), "Access: buyer cannot refund");
        _check(!_refund(stranger), "Access: stranger cannot refund");
        (bool ok, ) = _readBalance(stranger);
        _check(!ok, "Access: stranger cannot read balance");
    }

    function test_CannotTwice() public {
        _setup();
        _check(_release(buyer), "Twice: first release ok");
        _check(!_release(arbiter), "Twice: second release revert");
        _check(!_refund(arbiter), "Twice: refund after release revert");

        _setup();
        _check(_refund(seller), "Twice: first refund ok");
        _check(!_refund(arbiter), "Twice: second refund revert");
        _check(!_release(arbiter), "Twice: release after refund revert");
    }

    function test_BalanceAndStatus() public {
        _setup();
        (bool okBalance, uint256 balance) = _readBalance(buyer);
        _check(okBalance && balance == 1 ether, "Balance: 1 ether");
        (bool okStatus, bool status) = _readStatus(buyer);
        _check(okStatus && !status, "Status: false before release");

        _release(buyer);
        (, status) = _readStatus(buyer);
        _check(status, "Status: true after release");
    }
}
