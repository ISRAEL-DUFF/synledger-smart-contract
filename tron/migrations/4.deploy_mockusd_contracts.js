const MockUSDC = artifacts.require('./contracts/mock/MockUSDC');
const MockUSDT = artifacts.require('./contracts/mock/MockUSDT');

require('dotenv').config();

module.exports = async function (deployer, network, accounts) {
    // Deploy MockUSDC
    await deployer.deploy(MockUSDC, 1000000000000000000n);

    // Deploy MockUSDT
    await deployer.deploy(MockUSDT, 1000000000000000000n);
};
