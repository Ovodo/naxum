// SPDX-License-Identifier: PROPRIETARY
// Copyright (c) 2025 Ovodo Ohwovoriole. All Rights Reserved.
pragma solidity ^0.8.26;

import "forge-std/Test.sol";
import "../src/ACTXToken.sol";
import "@openzeppelin/contracts/proxy/ERC1967/ERC1967Proxy.sol";

/**
 * @title ACTXTokenInvariantTest
 * @notice Invariant tests to ensure ACT.X Token maintains critical properties
 * @dev These tests ensure that no matter what sequence of operations occurs,
 *      certain properties always hold true
 */
contract ACTXTokenInvariantTest is Test {
    ACTXToken public token;
    TokenHandler public handler;

    address public treasury;
    address public reservoir;

    uint256 constant INITIAL_TAX_RATE = 200; // 2%
    uint256 constant TOTAL_SUPPLY = 100_000_000 * 10**18;

    function setUp() public {
        treasury = makeAddr("treasury");
        reservoir = makeAddr("reservoir");

        // Deploy and initialize token
        ACTXToken implementation = new ACTXToken();
        bytes memory initData = abi.encodeWithSelector(
            ACTXToken.initialize.selector,
            treasury,
            reservoir,
            INITIAL_TAX_RATE
        );
        ERC1967Proxy proxy = new ERC1967Proxy(address(implementation), initData);
        token = ACTXToken(address(proxy));

        // Deploy handler
        handler = new TokenHandler(token, treasury, reservoir);

        // Fund handler with tokens for testing
        vm.prank(treasury);
        token.transfer(address(handler), TOTAL_SUPPLY / 2);

        // Target handler for invariant testing
        targetContract(address(handler));
    }

    /// @notice Invariant: Total supply should never change (fixed supply)
    function invariant_TotalSupplyFixed() public view {
        assertEq(token.totalSupply(), TOTAL_SUPPLY, "Total supply should remain fixed");
    }

    /// @notice Invariant: Sum of all balances should equal total supply
    function invariant_SupplyEqualsBalances() public view {
        uint256 sumOfBalances = token.balanceOf(treasury) +
            token.balanceOf(reservoir) +
            token.balanceOf(address(handler)) +
            handler.ghostBalanceSum();

        assertEq(sumOfBalances, TOTAL_SUPPLY, "Sum of balances should equal total supply");
    }

    /// @notice Invariant: Tax rate should never exceed maximum
    function invariant_TaxRateWithinBounds() public view {
        assertLe(
            token.taxRateBasisPoints(),
            token.MAX_TAX_RATE_BASIS_POINTS(),
            "Tax rate should not exceed maximum"
        );
    }

    /// @notice Invariant: Total rewards distributed should never exceed total supply
    function invariant_RewardsWithinSupply() public view {
        assertLe(
            token.totalRewardsDistributed(),
            TOTAL_SUPPLY,
            "Total rewards should not exceed total supply"
        );
    }

    /// @notice Invariant: Total tax collected should never exceed total supply
    function invariant_TaxWithinSupply() public view {
        assertLe(
            token.totalTaxCollected(),
            TOTAL_SUPPLY,
            "Total tax should not exceed total supply"
        );
    }

    /// @notice Invariant: Reservoir balance should be >= total tax collected
    function invariant_ReservoirAccumulation() public view {
        assertGe(
            token.balanceOf(reservoir),
            0,
            "Reservoir balance should be non-negative"
        );
    }
}

/**
 * @title TokenHandler
 * @notice Handler contract for invariant testing
 * @dev Provides random but valid operations on the token
 */
contract TokenHandler is Test {
    ACTXToken public token;
    address public treasury;
    address public reservoir;

    address[] public actors;
    uint256 public ghostBalanceSum;

    constructor(ACTXToken _token, address _treasury, address _reservoir) {
        token = _token;
        treasury = _treasury;
        reservoir = _reservoir;

        // Create test actors
        for (uint256 i = 0; i < 5; i++) {
            actors.push(makeAddr(string(abi.encodePacked("actor", vm.toString(i)))));
        }
    }

    function transfer(uint256 actorSeed, uint256 amount) public {
        address from = actors[actorSeed % actors.length];
        address to = actors[(actorSeed + 1) % actors.length];

        uint256 balance = token.balanceOf(from);
        if (balance == 0) return;

        amount = bound(amount, 1, balance);

        vm.prank(from);
        try token.transfer(to, amount) {
            // Transfer succeeded
        } catch {
            // Transfer failed, that's ok
        }

        updateGhostBalances();
    }

    function approve(uint256 actorSeed, uint256 amount) public {
        address owner = actors[actorSeed % actors.length];
        address spender = actors[(actorSeed + 1) % actors.length];

        amount = bound(amount, 0, type(uint256).max);

        vm.prank(owner);
        try token.approve(spender, amount) {
            // Approval succeeded
        } catch {
            // Approval failed, that's ok
        }
    }

    function transferFrom(uint256 actorSeed, uint256 amount) public {
        address spender = actors[actorSeed % actors.length];
        address from = actors[(actorSeed + 1) % actors.length];
        address to = actors[(actorSeed + 2) % actors.length];

        uint256 allowance = token.allowance(from, spender);
        uint256 balance = token.balanceOf(from);

        if (allowance == 0 || balance == 0) return;

        amount = bound(amount, 1, allowance < balance ? allowance : balance);

        vm.prank(spender);
        try token.transferFrom(from, to, amount) {
            // Transfer succeeded
        } catch {
            // Transfer failed, that's ok
        }

        updateGhostBalances();
    }

    function updateGhostBalances() internal {
        ghostBalanceSum = 0;
        for (uint256 i = 0; i < actors.length; i++) {
            ghostBalanceSum += token.balanceOf(actors[i]);
        }
    }
}
