// SPDX-License-Identifier: PROPRIETARY
// Copyright (c) 2025 Ovodo Ohwovoriole. All Rights Reserved.
pragma solidity ^0.8.26;

import "forge-std/Script.sol";
import "../src/ACTXToken.sol";
import "@openzeppelin/contracts/proxy/ERC1967/ERC1967Proxy.sol";

/**
 * @title DeployACTXToken
 * @notice Deployment script for ACT.X Token on Sepolia Testnet or Base Mainnet
 * @dev Usage:
 *      Sepolia: forge script script/DeployACTXToken.s.sol:DeployACTXToken --rpc-url $SEPOLIA_RPC_URL --broadcast --verify
 *      Base: forge script script/DeployACTXToken.s.sol:DeployACTXToken --rpc-url $BASE_RPC_URL --broadcast --verify
 */
contract DeployACTXToken is Script {
    // Configuration - UPDATE THESE BEFORE DEPLOYMENT
    address constant TREASURY_MULTISIG = 0x0000000000000000000000000000000000000001; // TODO: Replace with actual multi-sig
    address constant RESERVOIR_ADDRESS = 0x0000000000000000000000000000000000000002; // TODO: Replace with actual reservoir
    uint256 constant INITIAL_TAX_RATE = 200; // 2% (200 basis points)

    function run() external {
        // Get deployer private key from environment
        uint256 deployerPrivateKey = vm.envUint("PRIVATE_KEY");
        
        vm.startBroadcast(deployerPrivateKey);

        // 1. Deploy implementation contract
        console.log("Deploying ACTXToken implementation...");
        ACTXToken implementation = new ACTXToken();
        console.log("Implementation deployed at:", address(implementation));

        // 2. Prepare initialization data
        bytes memory initData = abi.encodeWithSelector(
            ACTXToken.initialize.selector,
            TREASURY_MULTISIG,
            RESERVOIR_ADDRESS,
            INITIAL_TAX_RATE
        );

        // 3. Deploy proxy
        console.log("Deploying ERC1967Proxy...");
        ERC1967Proxy proxy = new ERC1967Proxy(
            address(implementation),
            initData
        );
        console.log("Proxy deployed at:", address(proxy));

        // 4. Get token instance
        ACTXToken token = ACTXToken(address(proxy));

        // 5. Log deployment info
        console.log("\n=== Deployment Summary ===");
        console.log("Network:", block.chainid);
        console.log("Implementation:", address(implementation));
        console.log("Proxy (Token):", address(proxy));
        console.log("Treasury:", TREASURY_MULTISIG);
        console.log("Reservoir:", RESERVOIR_ADDRESS);
        console.log("Initial Tax Rate:", INITIAL_TAX_RATE, "basis points");
        console.log("\n=== Token Info ===");
        console.log("Name:", token.name());
        console.log("Symbol:", token.symbol());
        console.log("Total Supply:", token.totalSupply());
        console.log("Treasury Balance:", token.balanceOf(TREASURY_MULTISIG));

        vm.stopBroadcast();

        // 6. Save deployment addresses
        string memory json = "deployment";
        vm.serializeAddress(json, "implementation", address(implementation));
        vm.serializeAddress(json, "proxy", address(proxy));
        vm.serializeAddress(json, "treasury", TREASURY_MULTISIG);
        vm.serializeAddress(json, "reservoir", RESERVOIR_ADDRESS);
        vm.serializeUint(json, "chainId", block.chainid);
        string memory finalJson = vm.serializeUint(json, "timestamp", block.timestamp);
        
        string memory filename = string.concat("./deployments/", vm.toString(block.chainid), ".json");
        vm.writeJson(finalJson, filename);
        console.log("\nDeployment info saved to:", filename);
    }
}

/**
 * @title UpgradeACTXToken
 * @notice Script to upgrade ACT.X Token to a new implementation
 * @dev Must be called by an address with UPGRADER_ROLE (multi-sig)
 */
contract UpgradeACTXToken is Script {
    function run() external {
        // Load existing deployment
        uint256 chainId = block.chainid;
        string memory filename = string.concat("./deployments/", vm.toString(chainId), ".json");
        string memory json = vm.readFile(filename);
        
        address proxyAddress = vm.parseJsonAddress(json, ".proxy");
        
        console.log("Upgrading ACTXToken at:", proxyAddress);

        uint256 deployerPrivateKey = vm.envUint("PRIVATE_KEY");
        
        vm.startBroadcast(deployerPrivateKey);

        // Deploy new implementation
        console.log("Deploying new implementation...");
        ACTXToken newImplementation = new ACTXToken();
        console.log("New implementation deployed at:", address(newImplementation));

        // Upgrade proxy
        ACTXToken token = ACTXToken(proxyAddress);
        console.log("Upgrading proxy...");
        token.upgradeToAndCall(address(newImplementation), "");

        console.log("\n=== Upgrade Complete ===");
        console.log("Proxy:", proxyAddress);
        console.log("New Implementation:", address(newImplementation));

        vm.stopBroadcast();
    }
}
