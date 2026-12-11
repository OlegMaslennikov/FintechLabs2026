// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "./escrow.sol";

contract Actor {
    receive() external payable {}

    function callRelease(Escrow _escrow) external {
        _escrow.releaseFunds();
    }

    function callRefund(Escrow _escrow) external {
        _escrow.refundBuyer();
    }
}

contract EscrowTest {
    event TestPassed(string name);
    event TestFailed(string name, string reason);

    Actor seller;
    Actor arbiter;
    Actor stranger;
    Escrow escrow;

    receive() external payable {}

    function _check(bool condition, string memory name) internal {
        if (condition) emit TestPassed(name);
        else emit TestFailed(name, "Failed");
    }

    function _setup() internal {
        seller = new Actor();
        arbiter = new Actor();
        stranger = new Actor();

        escrow = new Escrow{value: 1 ether}(
            payable(address(seller)), 
            address(arbiter)
        );
    }

    function runAllTests() external {
        test_Deposit();
        test_Release();
        test_Refund();
        test_AccessDenied();
        test_CannotTwice();
    }

    function test_Deposit() public {
        _setup();
        _check(escrow.amount() == 1 ether, "Deposit: amount");
        _check(address(escrow.buyer()) == address(this), "Deposit: buyer is test");
        _check(address(escrow.seller()) == address(seller), "Deposit: seller");
        _check(escrow.arbiter() == address(arbiter), "Deposit: arbiter");
        _check(address(escrow).balance == 1 ether, "Deposit: balance");
    }

    function test_Release() public {
        _setup();
        uint256 sellerBefore = address(seller).balance;
        escrow.releaseFunds();
        _check(address(seller).balance == sellerBefore + 1 ether, "Release: buyer ok");

        _setup();
        sellerBefore = address(seller).balance;
        arbiter.callRelease(escrow);
        _check(address(seller).balance == sellerBefore + 1 ether, "Release: arbiter ok");
    }

    function test_Refund() public {
        _setup();
        uint256 thisBefore = address(this).balance;
        seller.callRefund(escrow);
        _check(address(this).balance == thisBefore + 1 ether, "Refund: seller ok");

        _setup();
        thisBefore = address(this).balance;
        arbiter.callRefund(escrow);
        _check(address(this).balance == thisBefore + 1 ether, "Refund: arbiter ok");
    }

    function test_AccessDenied() public {
        _setup();
        try seller.callRelease(escrow) { _check(false, "Access: seller release"); } catch { _check(true, "Access: seller release"); }
        try arbiter.callRefund(escrow) { _check(false, "Access: arbiter refund"); } catch { _check(true, "Access: arbiter refund"); }
        try stranger.callRelease(escrow) { _check(false, "Access: stranger release"); } catch { _check(true, "Access: stranger release"); }
    }

    function test_CannotTwice() public {
        _setup();
        escrow.releaseFunds();
        try arbiter.callRelease(escrow) { _check(false, "Twice: second release"); } catch { _check(true, "Twice: second release"); }
    }
}
