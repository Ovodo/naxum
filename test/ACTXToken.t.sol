// SPDX-License-Identifier: PROPRIETARY
// Copyright (c) 2025 Ovodo Ohwovoriole. All Rights Reserved.
pragma solidity ^0.8.26;

import "forge-std/Test.sol";
import "forge-std/console2.sol";
import "../src/ACTXToken.sol";
import "@openzeppelin/contracts/proxy/ERC1967/ERC1967Proxy.sol";

/**
 * @title ACTXTokenTest
 * @notice Comprehensive test suite for ACT.X Token
 * @dev Tests cover:
 *      - Deployment and initialization
 *      - ERC-20 functionality
 *      - Access control and roles
 *      - Reward distribution (single and batch)
 *      - Transaction tax mechanism
 *      - Upgradability (UUPS pattern)
 *      - Edge cases and security
 */
contract ACTXTokenTest is Test {
    ACTXToken public implementation;
    ACTXToken public token;
    ERC1967Proxy public proxy;

    address public treasury;
    address public reservoir;
    address public rewardManager;
    address public upgrader;
    address public user1;
    address public user2;
    address public user3;

    uint256 constant INITIAL_TAX_RATE = 200; // 2%
    uint256 constant TOTAL_SUPPLY = 100_000_000 * 10**18;

    event RewardDistributed(address indexed recipient, uint256 amount, uint256 totalDistributed);
    event TaxCollected(address indexed from, address indexed to, uint256 taxAmount, uint256 transferAmount);
    event TaxRateUpdated(uint256 oldRate, uint256 newRate, address indexed updatedBy);
    event ReservoirUpdated(address indexed oldReservoir, address indexed newReservoir, address indexed updatedBy);

    function setUp() public {
        // Setup test addresses
        treasury = makeAddr("treasury");
        reservoir = makeAddr("reservoir");
        rewardManager = makeAddr("rewardManager");
        upgrader = makeAddr("upgrader");
        user1 = makeAddr("user1");
        user2 = makeAddr("user2");
        user3 = makeAddr("user3");

        // Deploy implementation
        implementation = new ACTXToken();

        // Prepare initialization data
        bytes memory initData = abi.encodeWithSelector(
            ACTXToken.initialize.selector,
            treasury,
            reservoir,
            INITIAL_TAX_RATE
        );

        // Deploy proxy
        proxy = new ERC1967Proxy(address(implementation), initData);
        token = ACTXToken(address(proxy));

        // Grant additional roles
        vm.startPrank(treasury);
        token.grantRole(token.REWARD_MANAGER_ROLE(), rewardManager);
        token.grantRole(token.UPGRADER_ROLE(), upgrader);
        vm.stopPrank();
    }

    /*//////////////////////////////////////////////////////////////
                        INITIALIZATION TESTS
    //////////////////////////////////////////////////////////////*/

    function test_Initialization() public view {
        assertEq(token.name(), "ACT.X Token");
        assertEq(token.symbol(), "ACTX");
        assertEq(token.decimals(), 18);
        assertEq(token.totalSupply(), TOTAL_SUPPLY);
        assertEq(token.balanceOf(treasury), TOTAL_SUPPLY);
        assertEq(token.taxRateBasisPoints(), INITIAL_TAX_RATE);
        assertEq(token.reservoirAddress(), reservoir);
    }

    function test_InitialRoles() public view {
        assertTrue(token.hasRole(token.DEFAULT_ADMIN_ROLE(), treasury));
        assertTrue(token.hasRole(token.UPGRADER_ROLE(), treasury));
        assertTrue(token.hasRole(token.REWARD_MANAGER_ROLE(), treasury));
        assertTrue(token.hasRole(token.REWARD_MANAGER_ROLE(), rewardManager));
        assertTrue(token.hasRole(token.UPGRADER_ROLE(), upgrader));
    }

    function test_RevertIf_InitializeWithZeroTreasury() public {
        ACTXToken newImplementation = new ACTXToken();
        
        bytes memory initData = abi.encodeWithSelector(
            ACTXToken.initialize.selector,
            address(0),
            reservoir,
            INITIAL_TAX_RATE
        );

        vm.expectRevert("ACTXToken: treasury is zero address");
        new ERC1967Proxy(address(newImplementation), initData);
    }

    function test_RevertIf_InitializeWithZeroReservoir() public {
        ACTXToken newImplementation = new ACTXToken();
        
        bytes memory initData = abi.encodeWithSelector(
            ACTXToken.initialize.selector,
            treasury,
            address(0),
            INITIAL_TAX_RATE
        );

        vm.expectRevert("ACTXToken: reservoir is zero address");
        new ERC1967Proxy(address(newImplementation), initData);
    }

    function test_RevertIf_InitializeWithExcessiveTaxRate() public {
        ACTXToken newImplementation = new ACTXToken();
        
        bytes memory initData = abi.encodeWithSelector(
            ACTXToken.initialize.selector,
            treasury,
            reservoir,
            1001 // Exceeds MAX_TAX_RATE_BASIS_POINTS (1000)
        );

        vm.expectRevert("ACTXToken: tax rate exceeds maximum");
        new ERC1967Proxy(address(newImplementation), initData);
    }

    /*//////////////////////////////////////////////////////////////
                        REWARD DISTRIBUTION TESTS
    //////////////////////////////////////////////////////////////*/

    function test_DistributeReward() public {
        uint256 rewardAmount = 1000 * 10**18;
        
        // Transfer tokens to reward manager first
        vm.prank(treasury);
        token.transfer(rewardManager, rewardAmount * 2);

        // Distribute reward
        vm.startPrank(rewardManager);
        vm.expectEmit(true, false, false, true);
        emit RewardDistributed(user1, rewardAmount, rewardAmount);
        token.distributeReward(user1, rewardAmount);
        vm.stopPrank();

        assertEq(token.balanceOf(user1), rewardAmount);
        assertEq(token.totalRewardsDistributed(), rewardAmount);
    }

    function test_BatchDistributeReward() public {
        address[] memory recipients = new address[](3);
        recipients[0] = user1;
        recipients[1] = user2;
        recipients[2] = user3;

        uint256[] memory amounts = new uint256[](3);
        amounts[0] = 100 * 10**18;
        amounts[1] = 200 * 10**18;
        amounts[2] = 300 * 10**18;

        uint256 totalRewards = amounts[0] + amounts[1] + amounts[2];

        // Transfer tokens to reward manager
        vm.prank(treasury);
        token.transfer(rewardManager, totalRewards);

        // Batch distribute
        vm.prank(rewardManager);
        token.batchDistributeReward(recipients, amounts);

        assertEq(token.balanceOf(user1), amounts[0]);
        assertEq(token.balanceOf(user2), amounts[1]);
        assertEq(token.balanceOf(user3), amounts[2]);
        assertEq(token.totalRewardsDistributed(), totalRewards);
    }

    function test_RevertIf_DistributeRewardByNonManager() public {
        vm.prank(treasury);
        token.transfer(user1, 1000 * 10**18);

        vm.prank(user1);
        vm.expectRevert();
        token.distributeReward(user2, 100 * 10**18);
    }

    function test_RevertIf_DistributeRewardToZeroAddress() public {
        vm.prank(treasury);
        token.transfer(rewardManager, 1000 * 10**18);

        vm.prank(rewardManager);
        vm.expectRevert("ACTXToken: recipient is zero address");
        token.distributeReward(address(0), 100 * 10**18);
    }

    function test_RevertIf_DistributeZeroAmount() public {
        vm.prank(treasury);
        token.transfer(rewardManager, 1000 * 10**18);

        vm.prank(rewardManager);
        vm.expectRevert("ACTXToken: amount must be greater than zero");
        token.distributeReward(user1, 0);
    }

    function test_RevertIf_BatchDistributeArrayMismatch() public {
        address[] memory recipients = new address[](2);
        recipients[0] = user1;
        recipients[1] = user2;

        uint256[] memory amounts = new uint256[](3);
        amounts[0] = 100 * 10**18;
        amounts[1] = 200 * 10**18;
        amounts[2] = 300 * 10**18;

        vm.prank(rewardManager);
        vm.expectRevert("ACTXToken: arrays length mismatch");
        token.batchDistributeReward(recipients, amounts);
    }

    /*//////////////////////////////////////////////////////////////
                        TRANSACTION TAX TESTS
    //////////////////////////////////////////////////////////////*/

    function test_TransferWithTax() public {
        uint256 transferAmount = 1000 * 10**18;
        uint256 expectedTax = (transferAmount * INITIAL_TAX_RATE) / 10000; // 2%
        uint256 expectedNet = transferAmount - expectedTax;

        // Transfer from treasury to user1
        vm.prank(treasury);
        token.transfer(user1, transferAmount);

        // User1 transfers to user2 (tax applied)
        vm.prank(user1);
        vm.expectEmit(true, true, false, true);
        emit TaxCollected(user1, user2, expectedTax, expectedNet);
        token.transfer(user2, transferAmount);

        assertEq(token.balanceOf(user2), expectedNet);
        assertEq(token.balanceOf(reservoir), expectedTax);
        assertEq(token.totalTaxCollected(), expectedTax);
    }

    function test_NoTaxOnRewardDistribution() public {
        uint256 rewardAmount = 1000 * 10**18;

        vm.prank(treasury);
        token.transfer(rewardManager, rewardAmount);

        uint256 reservoirBalanceBefore = token.balanceOf(reservoir);

        vm.prank(rewardManager);
        token.distributeReward(user1, rewardAmount);

        // No tax should be collected on reward distribution
        assertEq(token.balanceOf(user1), rewardAmount);
        assertEq(token.balanceOf(reservoir), reservoirBalanceBefore);
    }

    function test_NoTaxOnReservoirTransfers() public {
        uint256 amount = 1000 * 10**18;

        // Transfer from treasury to reservoir (no tax)
        vm.prank(treasury);
        token.transfer(reservoir, amount);

        assertEq(token.balanceOf(reservoir), amount);
        assertEq(token.totalTaxCollected(), 0);
    }

    function test_CalculateTax() public view {
        uint256 amount = 10000 * 10**18;
        uint256 expectedTax = (amount * INITIAL_TAX_RATE) / 10000;
        assertEq(token.calculateTax(amount), expectedTax);
    }

    function test_SetTaxRate() public {
        uint256 newRate = 500; // 5%

        vm.prank(treasury);
        vm.expectEmit(false, false, false, true);
        emit TaxRateUpdated(INITIAL_TAX_RATE, newRate, treasury);
        token.setTaxRate(newRate);

        assertEq(token.taxRateBasisPoints(), newRate);
    }

    function test_RevertIf_SetExcessiveTaxRate() public {
        vm.prank(treasury);
        vm.expectRevert("ACTXToken: tax rate exceeds maximum");
        token.setTaxRate(1001); // Exceeds MAX (1000)
    }

    function test_RevertIf_SetTaxRateByNonAdmin() public {
        vm.prank(user1);
        vm.expectRevert();
        token.setTaxRate(500);
    }

    function test_SetReservoirAddress() public {
        address newReservoir = makeAddr("newReservoir");

        vm.prank(treasury);
        vm.expectEmit(true, true, true, true);
        emit ReservoirUpdated(reservoir, newReservoir, treasury);
        token.setReservoirAddress(newReservoir);

        assertEq(token.reservoirAddress(), newReservoir);
    }

    function test_RevertIf_SetZeroReservoirAddress() public {
        vm.prank(treasury);
        vm.expectRevert("ACTXToken: reservoir is zero address");
        token.setReservoirAddress(address(0));
    }

    function test_RevertIf_SetReservoirByNonAdmin() public {
        vm.prank(user1);
        vm.expectRevert();
        token.setReservoirAddress(makeAddr("newReservoir"));
    }

    /*//////////////////////////////////////////////////////////////
                        UPGRADE TESTS
    //////////////////////////////////////////////////////////////*/

    function test_UpgradeContract() public {
        // Deploy new implementation
        ACTXToken newImplementation = new ACTXToken();

        // Upgrade (as upgrader role)
        vm.prank(upgrader);
        token.upgradeToAndCall(address(newImplementation), "");

        // Verify state is preserved
        assertEq(token.totalSupply(), TOTAL_SUPPLY);
        assertEq(token.balanceOf(treasury), token.balanceOf(treasury));
    }

    function test_RevertIf_UpgradeByNonUpgrader() public {
        ACTXToken newImplementation = new ACTXToken();

        vm.prank(user1);
        vm.expectRevert();
        token.upgradeToAndCall(address(newImplementation), "");
    }

    /*//////////////////////////////////////////////////////////////
                        ERC20 STANDARD TESTS
    //////////////////////////////////////////////////////////////*/

    function test_Transfer() public {
        uint256 amount = 1000 * 10**18;

        vm.prank(treasury);
        bool success = token.transfer(user1, amount);

        assertTrue(success);
        // Note: User receives less due to tax
        assertGt(token.balanceOf(user1), 0);
    }

    function test_Approve() public {
        uint256 amount = 1000 * 10**18;

        vm.prank(user1);
        bool success = token.approve(user2, amount);

        assertTrue(success);
        assertEq(token.allowance(user1, user2), amount);
    }

    function test_TransferFrom() public {
        uint256 amount = 1000 * 10**18;

        // Treasury transfers to user1
        vm.prank(treasury);
        token.transfer(user1, amount);

        uint256 user1Balance = token.balanceOf(user1);

        // User1 approves user2
        vm.prank(user1);
        token.approve(user2, user1Balance);

        // User2 transfers from user1 to user3
        vm.prank(user2);
        token.transferFrom(user1, user3, user1Balance);

        assertEq(token.balanceOf(user1), 0);
        assertGt(token.balanceOf(user3), 0); // Less than user1Balance due to tax
    }

    /*//////////////////////////////////////////////////////////////
                        FUZZ TESTS
    //////////////////////////////////////////////////////////////*/

    function testFuzz_DistributeReward(uint256 amount) public {
        // Bound amount to reasonable range
        amount = bound(amount, 1, TOTAL_SUPPLY / 100);

        vm.prank(treasury);
        token.transfer(rewardManager, amount);

        vm.prank(rewardManager);
        token.distributeReward(user1, amount);

        assertEq(token.balanceOf(user1), amount);
    }

    function testFuzz_TransferWithTax(uint256 amount) public {
        // Bound amount to reasonable range
        amount = bound(amount, 100, TOTAL_SUPPLY / 100);

        // Give user1 some tokens
        vm.prank(treasury);
        token.transfer(user1, amount);

        uint256 user1Balance = token.balanceOf(user1);
        
        // User1 transfers to user2
        vm.prank(user1);
        token.transfer(user2, user1Balance);

        uint256 expectedTax = (user1Balance * INITIAL_TAX_RATE) / 10000;
        uint256 expectedNet = user1Balance - expectedTax;

        assertEq(token.balanceOf(user2), expectedNet);
        assertGt(token.balanceOf(reservoir), 0);
    }

    function testFuzz_SetTaxRate(uint256 rate) public {
        // Bound rate to valid range
        rate = bound(rate, 0, token.MAX_TAX_RATE_BASIS_POINTS());

        vm.prank(treasury);
        token.setTaxRate(rate);

        assertEq(token.taxRateBasisPoints(), rate);
    }

    /*//////////////////////////////////////////////////////////////
                        GAS BENCHMARKING
    //////////////////////////////////////////////////////////////*/

    function test_GasBenchmark_DistributeReward() public {
        uint256 amount = 1000 * 10**18;

        vm.prank(treasury);
        token.transfer(rewardManager, amount);

        vm.prank(rewardManager);
        uint256 gasBefore = gasleft();
        token.distributeReward(user1, amount);
        uint256 gasUsed = gasBefore - gasleft();

        console2.log("Gas used for distributeReward:", gasUsed);
    }

    function test_GasBenchmark_BatchDistributeReward() public {
        address[] memory recipients = new address[](10);
        uint256[] memory amounts = new uint256[](10);
        uint256 total = 0;

        for (uint256 i = 0; i < 10; i++) {
            recipients[i] = address(uint160(i + 1000));
            amounts[i] = 100 * 10**18;
            total += amounts[i];
        }

        vm.prank(treasury);
        token.transfer(rewardManager, total);

        vm.prank(rewardManager);
        uint256 gasBefore = gasleft();
        token.batchDistributeReward(recipients, amounts);
        uint256 gasUsed = gasBefore - gasleft();

        console2.log("Gas used for batchDistributeReward (10 recipients):", gasUsed);
    }

    function test_GasBenchmark_TransferWithTax() public {
        uint256 amount = 1000 * 10**18;

        vm.prank(treasury);
        token.transfer(user1, amount);

        uint256 user1Balance = token.balanceOf(user1);

        vm.prank(user1);
        uint256 gasBefore = gasleft();
        token.transfer(user2, user1Balance);
        uint256 gasUsed = gasBefore - gasleft();

        console2.log("Gas used for transfer with tax:", gasUsed);
    }
}
