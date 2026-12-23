import { expect } from "chai";
import { network } from "hardhat";

describe("Escrow Contract Tests", function () {
  let escrow;
  let buyer, seller, arbiter, stranger;
  let ethers;
  let DEPOSIT;
  let deploy;

  const ERR = {
    deposit: "Escrow: deposit required",
    zeroAddr: "Escrow: zero address",
    sameParties: "Escrow: parties must differ",
    settled: "Escrow: already settled",
    notParty: "Escrow: caller is not a party",
    buyerArbiter: "Escrow: only buyer or arbiter",
    sellerArbiter: "Escrow: only seller or arbiter",
    directPayments: "Escrow: direct payments disabled"
  };

  beforeEach(async function () {
    ({ ethers } = await network.connect());
    
    DEPOSIT = ethers.parseEther("1.0");
    [buyer, seller, arbiter, stranger] = await ethers.getSigners();

    deploy = async function(_seller, _arbiter, _value = DEPOSIT) {
      const Escrow = await ethers.getContractFactory("Escrow", buyer);
      const contract = await Escrow.deploy(_seller, _arbiter, { value: _value });
      await contract.waitForDeployment();
      return contract;
    };

    escrow = await deploy(seller.address, arbiter.address, DEPOSIT);
  });

  describe("1. Депозит средств покупателем", function () {
    it("баланс контракта равен депозиту, getBalance() совпадает", async function () {
      expect(await ethers.provider.getBalance(await escrow.getAddress())).to.equal(DEPOSIT);
      expect(await escrow.getBalance()).to.equal(DEPOSIT);
    });

    it("ревертит, если стороны совпадают (3 случая)", async function () {
      await expect(deploy(buyer.address, arbiter.address, DEPOSIT)).to.be.revertedWith(ERR.sameParties);
      await expect(deploy(seller.address, buyer.address, DEPOSIT)).to.be.revertedWith(ERR.sameParties);
      await expect(deploy(seller.address, seller.address, DEPOSIT)).to.be.revertedWith(ERR.sameParties);
    });
  });

  describe("2. Перевод средств продавцу (releaseToSeller)", function () {
    it("после release повторный release ревертит already settled", async function () {
      await escrow.connect(buyer).releaseToSeller();
      await expect(escrow.connect(buyer).releaseToSeller()).to.be.revertedWith(ERR.settled);
    });

    it("продавец не может сам отпустить деньги себе", async function () {
      await expect(escrow.connect(seller).releaseToSeller()).to.be.revertedWith(ERR.buyerArbiter);
    });

    it("посторонний не может вызвать releaseToSeller", async function () {
      await expect(escrow.connect(stranger).releaseToSeller()).to.be.revertedWith(ERR.notParty);
    });
  });

  describe("3. Возврат средств покупателю (refundToBuyer)", function () {
    it("после refund повторный refund ревертит already settled", async function () {
      await escrow.connect(seller).refundToBuyer();
      await expect(escrow.connect(seller).refundToBuyer()).to.be.revertedWith(ERR.settled);
    });

    it("покупатель не может сам себе вернуть депозит", async function () {
      await expect(escrow.connect(buyer).refundToBuyer()).to.be.revertedWith(ERR.sellerArbiter);
    });

    it("посторонний не может вызвать refundToBuyer", async function () {
      await expect(escrow.connect(stranger).refundToBuyer()).to.be.revertedWith(ERR.notParty);
    });
  });

    describe("4. Решение спора гарантом (arbiter)", function () {
    it("арбитр может отпустить деньги продавцу", async function () {
      const tx = escrow.connect(arbiter).releaseToSeller();
      
      await expect(tx).to.changeEtherBalances(ethers, [seller, escrow], [DEPOSIT, -DEPOSIT]);
      await expect(tx).to.emit(escrow, "Released").withArgs(arbiter.address, seller.address, DEPOSIT);

      expect(await escrow.state()).to.equal(1n); 
      expect(await escrow.isSettled()).to.equal(true);
    });

    it("арбитр может вернуть деньги покупателю", async function () {
      const tx = escrow.connect(arbiter).refundToBuyer();
      
      await expect(tx).to.changeEtherBalances(ethers, [buyer, escrow], [DEPOSIT, -DEPOSIT]);
      await expect(tx).to.emit(escrow, "Refunded").withArgs(arbiter.address, buyer.address, DEPOSIT);

      expect(await escrow.state()).to.equal(2n);
      expect(await escrow.isSettled()).to.equal(true);
    });

    it("арбитр не может принять два решения по одной сделке", async function () {
      await escrow.connect(arbiter).refundToBuyer();
      await expect(escrow.connect(arbiter).releaseToSeller()).to.be.revertedWith(ERR.settled);
      await expect(escrow.connect(arbiter).refundToBuyer()).to.be.revertedWith(ERR.settled);
    });

    it("решение арбитра фиксируется в событии с его адресом как by", async function () {
      await expect(escrow.connect(arbiter).releaseToSeller())
        .to.emit(escrow, "Released")
        .withArgs(arbiter.address, seller.address, DEPOSIT);
    });

    it("арбитр не получает деньги ни при каком исходе", async function () {
      const tx = escrow.connect(arbiter).releaseToSeller();
      
      await expect(tx).to.changeEtherBalances(ethers, [arbiter, seller, escrow], [0n, DEPOSIT, -DEPOSIT]);
      
      expect(await ethers.provider.getBalance(await escrow.getAddress())).to.equal(0n);
    });
  });
});