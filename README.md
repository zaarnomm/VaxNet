
## Overview

VaxNet is a blockchain-based vaccine tracking system that allows healthcare providers, patients, and authorities to record, verify, and manage vaccination records in a decentralized manner. The system ensures data integrity, prevents fraud, and provides a transparent yet private way to track immunizations globally.

## Key Features

- **Immutable Records**: All vaccination records are permanently stored on the blockchain
- **Healthcare Provider Management**: Register and manage authorized healthcare providers
- **Patient Privacy**: Patient data is hashed and only accessible by authorized parties
- **Vaccine Type Management**: Support for multiple vaccine types with detailed metadata
- **Batch Tracking**: Track vaccine batches for safety and recall purposes
- **Global Verification**: Verify vaccination status across jurisdictions
- **Administrative Controls**: Contract owner can manage system settings and providers

## Smart Contract Functions

### Healthcare Provider Management
- `register-provider`: Register new healthcare providers
- `deactivate-provider`: Deactivate providers if needed
- `get-provider-info`: Retrieve provider information

### Vaccine Management
- `add-vaccine-type`: Add new vaccine types to the system
- `update-vaccine-info`: Update vaccine information
- `get-vaccine-info`: Retrieve vaccine details

### Vaccination Records
- `record-vaccination`: Record a new vaccination
- `update-vaccination-status`: Update vaccination record status
- `verify-vaccination`: Verify a vaccination record
- `get-patient-vaccinations`: Retrieve patient's vaccination history

### Administrative Functions
- `pause-contract`: Emergency pause functionality
- `update-admin-settings`: Update contract parameters

## Data Structures

- **Provider**: Healthcare provider information and authorization status
- **Vaccine**: Vaccine type definitions with metadata
- **Vaccination Record**: Individual vaccination events with full traceability
- **Patient Data**: Hashed patient information for privacy

## Security Features

- Provider authorization system
- Contract owner controls
- Emergency pause functionality
- Input validation and error handling
- Privacy-preserving patient identification

## Usage

1. **Setup**: Deploy the contract and register initial healthcare providers
2. **Provider Registration**: Healthcare facilities register with the system
3. **Vaccine Types**: Add supported vaccine types to the registry
4. **Record Vaccinations**: Providers record patient vaccinations
5. **Verification**: Verify vaccination status for travel, work, or healthcare

## Development

### Prerequisites
- Clarinet CLI
- Node.js and npm
- Stacks wallet for testing

### Testing
```bash
clarinet check
clarinet test
```

### Deployment
```bash
clarinet deploy
```

## Contract Architecture

The VaxNet system uses a single main contract (`vaccine-tracker.clar`) that handles all core functionality. The contract is designed to be:

- **Self-contained**: No external dependencies or trait usage
- **Scalable**: Efficient data structures for global usage
- **Secure**: Multiple layers of authorization and validation
- **Transparent**: All records are verifiable on-chain

## Privacy Considerations

- Patient identities are hashed using SHA256
- Only authorized providers can access records
- Minimal personal data stored on-chain
- Compliance with healthcare privacy regulations

## License

This project is open source and available under the MIT License.