/* eslint-disable no-undef */
const { expect } = require("chai");

describe("EscrowGuarantor (Remix JS)", function () {
    let escrow, buyer, seller, guarantor, stranger;
    let DEPOSIT;
    let metadata;

    before(async () => {
        // Читаем артефакт один раз перед всеми тестами
        const raw = await remix.call(
            "fileManager",
            "getFile",
            "artifacts/EscrowGuarantor.json"
        );
        metadata = JSON.parse(raw);
    });

    beforeEach(async () => {
        // Получаем аккаунты из Remix VM
        const accounts = await web3.eth.getAccounts();
        [buyer, seller, guarantor, stranger] = accounts;

        DEPOSIT = ethers.utils.parseEther("1"); 

        // Подключаемся через web3.currentProvider
        const provider = new ethers.providers.Web3Provider(web3.currentProvider);
        const signer = provider.getSigner(buyer);

        const Escrow = new ethers.ContractFactory(
            metadata.abi,
            metadata.data.bytecode.object,
            signer
        );

        escrow = await Escrow.deploy(seller, guarantor, {
            value: DEPOSIT,
        });

        await escrow.deployed();
    });

    describe("1. Депозит средств покупателем", () => {
        it("блокирует средства на контракте и сохраняет стороны", async () => {
            expect(await escrow.buyer()).to.equal(buyer);
            expect(await escrow.seller()).to.equal(seller);
            expect(await escrow.guarantor()).to.equal(guarantor);
            expect(await escrow.getBalance()).to.equal(DEPOSIT);
            expect(await escrow.amount()).to.equal(DEPOSIT);
            expect(await escrow.isCompleted()).to.equal(false);
        });

        it("отклоняет деплой без средств", async () => {
            const provider = new ethers.providers.Web3Provider(web3.currentProvider);
            const signer = provider.getSigner(buyer);
            const Escrow = new ethers.ContractFactory(metadata.abi, metadata.data.bytecode.object, signer);

            let reverted = false;
            try {
                const bad = await Escrow.deploy(seller, guarantor);
                await bad.deployed();
            } catch (e) {
                reverted = true;
            }
            expect(reverted).to.equal(true, "deploy should revert without deposit");
        });

        it("отклоняет деплой при совпадении ролей", async () => {
            const provider = new ethers.providers.Web3Provider(web3.currentProvider);
            const signer = provider.getSigner(buyer);
            const Escrow = new ethers.ContractFactory(metadata.abi, metadata.data.bytecode.object, signer);

            let reverted1 = false;
            try {
                const bad = await Escrow.deploy(buyer, guarantor, { value: DEPOSIT });
                await bad.deployed();
            } catch (e) {
                reverted1 = true;
            }
            expect(reverted1).to.equal(true, "seller == buyer should revert");
        });
    });

    describe("2. Успешный перевод средств продавцу", () => {
        it("покупатель переводит средства продавцу", async () => {
            const provider = new ethers.providers.Web3Provider(web3.currentProvider);
            const signerBuyer = provider.getSigner(buyer);
            const escrowAsBuyer = escrow.connect(signerBuyer);

            const balanceBefore = await provider.getBalance(seller);
            const tx = await escrowAsBuyer.releaseToSeller();
            await tx.wait();

            const balanceAfter = await provider.getBalance(seller);
            expect(balanceAfter.sub(balanceBefore)).to.equal(DEPOSIT);

            expect(await escrow.isCompleted()).to.equal(true);
            expect(await escrow.getBalance()).to.equal(0);
        });

        it("гарант переводит средства продавцу (решение спора)", async () => {
            const provider = new ethers.providers.Web3Provider(web3.currentProvider);
            const signerGuarantor = provider.getSigner(guarantor);
            const escrowAsGuarantor = escrow.connect(signerGuarantor);

            const tx = await escrowAsGuarantor.releaseToSeller();
            await tx.wait();

            expect(await escrow.isCompleted()).to.equal(true);
        });

        it("запрещает постороннему вызывать releaseToSeller", async () => {
            const provider = new ethers.providers.Web3Provider(web3.currentProvider);
            const signerStranger = provider.getSigner(stranger);
            const escrowAsStranger = escrow.connect(signerStranger);

            let reverted = false;
            try {
                const tx = await escrowAsStranger.releaseToSeller();
                await tx.wait();
            } catch (e) {
                reverted = true;
            }
            expect(reverted).to.equal(true, "stranger should not release");
            expect(await escrow.isCompleted()).to.equal(false);
        });

        it("запрещает повторный перевод", async () => {
            const provider = new ethers.providers.Web3Provider(web3.currentProvider);
            const signerBuyer = provider.getSigner(buyer);
            const escrowAsBuyer = escrow.connect(signerBuyer);

            const tx1 = await escrowAsBuyer.releaseToSeller();
            await tx1.wait();

            let reverted = false;
            try {
                const tx2 = await escrowAsBuyer.releaseToSeller();
                await tx2.wait();
            } catch (e) {
                reverted = true;
            }
            expect(reverted).to.equal(true, "second release should revert");
        });
    });

    describe("3. Возврат средств покупателю", () => {
        it("продавец возвращает средства покупателю", async () => {
            const provider = new ethers.providers.Web3Provider(web3.currentProvider);
            const signerSeller = provider.getSigner(seller);
            const escrowAsSeller = escrow.connect(signerSeller);

            const balanceBefore = await provider.getBalance(buyer);
            const tx = await escrowAsSeller.refundToBuyer();
            await tx.wait();
            const balanceAfter = await provider.getBalance(buyer);

            expect(balanceAfter.gt(balanceBefore)).to.equal(true);
            expect(await escrow.isCompleted()).to.equal(true);
        });

        it("запрещает постороннему вызывать refundToBuyer", async () => {
            const provider = new ethers.providers.Web3Provider(web3.currentProvider);
            const signerStranger = provider.getSigner(stranger);
            const escrowAsStranger = escrow.connect(signerStranger);

            let reverted = false;
            try {
                const tx = await escrowAsStranger.refundToBuyer();
                await tx.wait();
            } catch (e) {
                reverted = true;
            }
            expect(reverted).to.equal(true);
        });
    });

    describe("4. Решение спора гарантом", () => {
        it("гарант возвращает средства покупателю", async () => {
            const provider = new ethers.providers.Web3Provider(web3.currentProvider);
            const signerGuarantor = provider.getSigner(guarantor);
            const escrowAsGuarantor = escrow.connect(signerGuarantor);

            const tx = await escrowAsGuarantor.refundToBuyer();
            await tx.wait();

            expect(await escrow.isCompleted()).to.equal(true);
            expect(await escrow.getBalance()).to.equal(0);
        });

        it("покупатель не может вызвать refundToBuyer сам", async () => {
            const provider = new ethers.providers.Web3Provider(web3.currentProvider);
            const signerBuyer = provider.getSigner(buyer);
            const escrowAsBuyer = escrow.connect(signerBuyer);

            let reverted = false;
            try {
                const tx = await escrowAsBuyer.refundToBuyer();
                await tx.wait();
            } catch (e) {
                reverted = true;
            }
            expect(reverted).to.equal(true);
        });

        it("продавец не может вызвать releaseToSeller сам", async () => {
            const provider = new ethers.providers.Web3Provider(web3.currentProvider);
            const signerSeller = provider.getSigner(seller);
            const escrowAsSeller = escrow.connect(signerSeller);

            let reverted = false;
            try {
                const tx = await escrowAsSeller.releaseToSeller();
                await tx.wait();
            } catch (e) {
                reverted = true;
            }
            expect(reverted).to.equal(true);
        });
    });

    describe("5. Проверка функции статуса", () => {
        it("getDealStatus корректно возвращает данные", async () => {
            const status = await escrow.getDealStatus();
            
            expect(status._buyer).to.equal(buyer);
            expect(status._seller).to.equal(seller);
            expect(status._guarantor).to.equal(guarantor);
            expect(status._amount.toString()).to.equal(DEPOSIT.toString());
            expect(status._balance.toString()).to.equal(DEPOSIT.toString());
            expect(status._isCompleted).to.equal(false);
        });
    });
});