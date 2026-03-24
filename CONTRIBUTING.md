# Contributing to NFT Marketplace Upgradeable

Thank you for your interest in contributing! This document provides guidelines and
instructions for contributing to this project.

## Getting Started

1. **Fork the repository** and clone your fork locally

2. **Install dependencies:**

   ```bash
   forge install
   ```

3. **Run the test suite** to ensure everything works:

   ```bash
   forge test
   ```

## Development Workflow

### Making Changes

1. Create a new branch for your feature or bugfix:

   ```bash
   git checkout -b feature/your-feature-name
   ```

2. Make your changes following our coding standards

3. **Run tests** to ensure nothing breaks:

   ```bash
   forge test -vv
   ```

4. **Update gas snapshots** if you modified contract logic:

   ```bash
   forge snapshot
   ```

5. **Format your code:**

   ```bash
   forge fmt
   ```

6. Commit your changes with clear, descriptive commit messages

### Testing Requirements

- All new features must include comprehensive tests
- Aim for 100% code coverage on new functionality
- Include both unit tests and fuzz tests where appropriate
- Test edge cases and error conditions

### Code Style

- Follow Solidity best practices and style guidelines
- Use clear, descriptive variable and function names
- Add NatSpec comments for all public and external functions
- Keep functions focused and modular

## Upgradeable Contracts

When working with upgradeable contracts in `src/upgradeable/`:

1. **Never modify storage layout** in existing contracts
   - Only append new state variables at the end
   - Never remove or reorder existing variables

2. **Use initializers, not constructors** for upgradeable contracts
   - Call `_disableInitializers()` in the implementation constructor
   - Use the `initializer` modifier on `initialize()` functions

3. **Inherit from `*Upgradeable` variants** of OpenZeppelin contracts
   - Never mix upgradeable and non-upgradeable base contracts

## Pull Request Process

1. **Update documentation** if you're changing functionality
   - Update README.md if needed
   - Add/update NatSpec comments
   - Update TEST_RESULTS.md with new test results

2. **Ensure CI passes:**
   - All tests must pass
   - Code must be formatted (`forge fmt --check`)
   - Build must succeed

3. **Describe your changes** in the PR description:
   - What problem does this solve?
   - How does it work?
   - Any breaking changes?
   - Screenshots/examples if applicable

4. **Request review** and address any feedback

## Reporting Bugs

- Use GitHub Issues to report bugs
- Include a clear description of the problem
- Provide steps to reproduce
- Include relevant error messages or logs
- Specify your environment (Foundry version, OS, etc.)

## Suggesting Features

- Open a GitHub Issue to discuss new features before implementing
- Clearly describe the use case and benefits
- Be open to discussion and alternative approaches

## Security

- **Never commit private keys or sensitive data**
- Report security vulnerabilities privately (see SECURITY.md)
- Follow security best practices for smart contract development
- Consider reentrancy, overflow, and access control implications

## Questions?

Feel free to open an issue for questions or clarifications. We're here to help!

## License

By contributing, you agree that your contributions will be licensed under the MIT License.
