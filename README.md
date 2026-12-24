# Inventory Management Backend

A backend system for managing products, warehouses, inventory levels, and stock movements across multiple warehouse locations.

The project is being developed using Python, FastAPI, and PostgreSQL, with an emphasis on database integrity, reliable inventory operations, transaction consistency, and practical backend engineering.

## 1. Project Overview

Businesses that purchase, store, sell, or manufacture physical goods need to maintain accurate inventory records.

This system aims to provide a centralised backend through which businesses can:

- Manage products and their details.
- Manage multiple warehouses.
- Track product quantities across warehouses.
- Monitor warehouse storage capacity.
- Record every stock movement.
- Track stock conditions, such as saleable, damaged, or expired.
- Manage employees and their permissions.
- Maintain an auditable history of inventory operations.

The backend will expose REST APIs so that frontend applications or other authorised clients can interact with the system.

## 2. Project Objectives

The primary objectives are:

1. Build a practical inventory management backend based on real business requirements.
2. Maintain accurate inventory balances across multiple warehouses.
3. Prevent invalid stock operations through application-level validation and database constraints.
4. Ensure stock-changing operations are atomic and consistent.
5. Maintain an immutable history of completed inventory transactions.
6. Implement authentication and role-based access control.
7. Develop reliable APIs with proper error handling and testing.
8. Gradually introduce advanced backend engineering concepts, including caching, concurrency control, containerisation, and monitoring.

## 3. Technology Stack

| Component | Technology |
|---|---|
| Programming language | Python 3.12 |
| Backend framework | FastAPI |
| Database | PostgreSQL 16 |
| ORM | SQLAlchemy |
| Database migrations | Alembic |
| API architecture | REST |
| Authentication | Email/password with token-based authentication |
| Testing | Pytest |
| Version control | Git and GitHub |

Planned technologies for later development:

- Redis
- Docker
- Deployment infrastructure
- Logging and monitoring tools

## 4. Core Entities

The initial system will contain the following core entities:

1. Product
2. Warehouse
3. Inventory
4. Inventory Transaction
5. Warehouse Transfer
6. User
7. Role and Permission

### 4.1 Product

A product represents an item that a business stores, purchases, sells, or distributes.

Proposed fields:

| Field | Description |
|---|---|
| Internal ID | Generated primary key |
| SKU | Unique business identifier |
| Name | Product name; duplicate names are allowed |
| Description | Optional product description |
| Purchase price | Current purchase price |
| Selling price | Current selling price |
| Unit of measurement | Pieces, kilograms, litres, boxes, etc. |
| Allows fractional quantity | Determines whether fractional quantities are permitted |
| Storage requirement per unit | Number of storage positions required per unit |
| Lifecycle status | Active, discontinued, or archived |

**Product identification**

- Every product will have a separate generated internal ID.
- SKU will be unique and case-insensitive.
- SKU is a business identifier, not the primary key.
- Changing a SKU must not change the product's internal identity or break its relationships.

**Pricing**

- Both purchase price and selling price will be maintained.
- Zero prices are permitted.
- Negative prices are prohibited.
- Monetary values will use appropriate decimal precision rather than floating-point arithmetic.
- Historical transactions will preserve the actual price applicable at transaction time.

**Quantity measurement**

Each product will have a defined unit of measurement.

Examples:
- Keyboard: pieces
- Rice: kilograms
- Oil: litres
- Packaged goods: boxes

Fractional quantities will be supported where appropriate. Products that cannot be divided, such as individual keyboards, must use whole-number quantities.

**Storage requirement**

Each product will have a storage requirement per unit, expressed in standardised storage positions.

For example:

- One keyboard requires 0.02 storage positions.
- 150 keyboards require 3 storage positions.

Storage requirement must be non-negative.

**Product lifecycle**

Products will have three lifecycle states:

| Status | Behaviour |
|---|---|
| Active | Normal operations are permitted, subject to other business rules |
| Discontinued | New supplier purchases are blocked, but existing saleable stock can still be sold |
| Archived | Normal stock operations are blocked; historical records and remaining stock balances are retained |

Additional rules:

- Discontinued products can still be transferred between warehouses.
- Necessary returns, inspections, and stock adjustments must follow their applicable business rules.
- Archived products cannot participate in normal stock operations.
- Archiving does not delete stock records or automatically write off remaining inventory.
- Remaining stock must be explicitly sold, transferred, disposed of, or otherwise accounted for.
- Exceptional operations on archived products require an authorised reactivation or controlled administrative process.

### 4.2 Warehouse

A warehouse represents a physical location where products are stored.

Proposed fields:

| Field | Description |
|---|---|
| Internal ID | Generated primary key |
| Warehouse code | Unique business identifier |
| Name | Warehouse name |
| Location | Physical location |
| Maximum capacity | Maximum available storage positions |
| Status | Active or inactive |

Business rules:

- Every warehouse has a separate generated internal ID.
- Warehouse codes are unique.
- Changing a warehouse code or location does not change its internal identity.
- Warehouse capacity is measured in integer storage positions.
- Capacity cannot be negative.
- An authorised user can update warehouse capacity.
- Capacity cannot be reduced below its current occupied capacity.
- A warehouse cannot be deactivated until all its stock has been cleared.
- Inactive warehouses cannot participate in normal stock operations.
- Historical warehouse records remain available.

A relocation of the same warehouse operation can retain its identity. A completely new or replacement warehouse should receive a new internal ID.

### 4.3 Inventory

Inventory represents the quantity of a particular product stored in a particular warehouse under a particular stock condition.

Proposed fields:

| Field | Description |
|---|---|
| Product ID | Reference to Product |
| Warehouse ID | Reference to Warehouse |
| Condition | Stock condition |
| Quantity | Quantity currently available in that condition |

**Stock conditions**

Every condition maintains an independent balance:

| Condition | Meaning |
|---|---|
| Saleable | Stock available for normal sales |
| Awaiting inspection | Stock that requires inspection or approval |
| Damaged | Physically damaged stock |
| Expired | Expired stock |

These conditions must not overlap.

For each product and warehouse combination, there can be one balance record per condition.

The database must enforce uniqueness for the combination:

`product_id + warehouse_id + condition`

**Inventory rules**

- Inventory quantity cannot become negative.
- Zero-quantity inventory records will be retained rather than deleted.
- Only saleable stock is available for normal sales.
- All physical stock conditions contribute to warehouse capacity consumption.
- Stock condition changes must be recorded as transactions.
- Customer returns initially enter awaiting-inspection stock.
- Approved returned stock can move into saleable stock.
- Rejected returned stock can be moved into an appropriate non-saleable condition.

**Quantity and storage capacity are independent measurements.**

For example, a warehouse might contain 150 keyboards. The inventory quantity is 150 pieces, while the storage consumption is 3 positions.

Storage consumption will be calculated separately for each product in each warehouse:

`Occupied positions = CEIL(quantity × storage requirement per unit)`

Total warehouse occupancy is the sum of these per-product allocations across all stock conditions.

`Available capacity = Maximum capacity − Occupied capacity`

Calculations must use suitable decimal arithmetic to avoid floating-point precision problems.

### 4.4 Inventory Transactions

Every stock-changing operation must be recorded.

A transaction represents an individual change to a product's inventory balance.

Proposed fields:

| Field | Description |
|---|---|
| Transaction ID | Unique transaction identifier |
| Product ID | Product involved |
| Warehouse ID | Warehouse involved |
| Condition | Stock condition affected |
| Quantity change | Signed quantity change |
| Transaction type | Type of operation |
| Created by | User responsible for the operation |
| Reason | Reason for the operation |
| Timestamp | Time of the operation |
| Transfer reference | Optional reference connecting warehouse transfer records |
| Transaction price | Actual transaction-time price, where applicable |

**Signed quantities**

- Positive quantity increases a stock balance.
- Negative quantity decreases a stock balance.

**Initial transaction types**

- Opening stock
- Purchase / supplier receipt
- Sale / dispatch
- Customer return
- Warehouse transfer out
- Warehouse transfer in
- Stock adjustment
- Damaged stock movement
- Expired stock movement
- Promotional stock issue

Transaction types must be associated with valid stock conditions and business rules.

**Transaction rules**

- Every employee-performed stock operation must record the responsible user.
- System-generated operations must use a designated system actor.
- Relevant transactions must include a reason.
- Completed transactions are immutable.
- Incorrect transactions must be corrected through new compensating or corrective transactions.
- Historical transaction prices must be preserved even when current product prices change.
- Customer returns should reference the original sale whenever possible.

### 4.5 Warehouse Transfers

A warehouse transfer moves stock from one warehouse to another.

A transfer will be represented by two linked inventory transaction records:

1. Source warehouse: negative quantity.
2. Destination warehouse: positive quantity.

Both records will share a transfer reference ID while retaining separate transaction IDs.

**Transfer rules**

- Both sides of a transfer must succeed or fail together.
- Transfers will be atomic and immediately completed in V1.
- A transfer cannot move more stock than is available in the source condition.
- If an employee wants to transfer less than the available or requested quantity, they must explicitly submit the lower quantity.
- The system must never silently reduce the requested quantity.
- Destination warehouse capacity must be validated.
- Transfers must record the source, destination, product, quantity, creator, reason, and timestamp.
- Warehouse transfers are not sales or purchases and are not blocked by product incoming/outgoing restrictions.

A pending dispatch-and-receipt workflow may be introduced in a later version.

### 4.6 Users, Roles, and Permissions

Users represent employees or administrators who interact with the system.

**User fields**

| Field | Description |
|---|---|
| User ID | Unique identifier |
| Name | User's name |
| Email | Unique login email |
| Password hash | Securely hashed password |
| Status | Active or inactive |

**Initial roles**

- Admin
- Manager
- Employee

The system will use role-based access control (RBAC).

Roles will have configurable permissions, allowing the business to define which operations each role can perform.

Initial responsibilities:

| Role | General responsibility |
|---|---|
| Admin | Manage users, roles, permissions, and system configuration |
| Manager | Manage inventory and operational activities |
| Employee | Perform authorised stock operations |

Exact permission assignments will be defined during the authentication and authorisation implementation.

**User rules**

- Passwords must never be stored in plaintext.
- Authentication will use email and password.
- Token-based authentication will protect API endpoints.
- Users can be deactivated instead of deleted.
- Historical transactions must retain the identity of the user who performed them.
- Every employee-performed stock operation must reference its creator.

## 5. Important Business Rules

The following rules apply across the system:

1. Product and warehouse internal IDs remain stable even if their business codes change.
2. Product SKUs and warehouse codes must be unique.
3. Product and warehouse records must not be physically deleted when historical transactions reference them.
4. Inventory quantities cannot become negative.
5. Inventory balances are maintained independently for each stock condition.
6. All physical stock conditions contribute to warehouse capacity.
7. Warehouse capacity cannot be exceeded.
8. A warehouse cannot be deactivated while stock remains.
9. A product can be discontinued while existing saleable stock remains available for sale.
10. Archived products cannot participate in normal stock operations.
11. Completed inventory transactions are immutable.
12. Warehouse transfers must be atomic.
13. Every stock-changing operation must be auditable.
14. Application validation and database constraints must both protect data integrity.
15. Concurrent stock operations must not produce inconsistent inventory balances.

## 6. API Architecture

The application will expose REST APIs through FastAPI.

Conceptually:

`Client → FastAPI → Business Logic → PostgreSQL`

Responsibilities:

- **API layer:** Receives requests, validates request structure, and returns responses.
- **Business logic layer:** Enforces inventory rules, permissions, and operational constraints.
- **Database layer:** Stores data and enforces relational integrity and database constraints.

The business logic must validate an operation before committing changes to the database.

For operations involving multiple related database changes, database transactions will ensure that either all changes succeed or none are committed.

## 7. Development Roadmap

### Phase 0 — Requirements and Planning

- [x] Define the project objective.
- [x] Identify core entities.
- [x] Define product requirements.
- [x] Define warehouse requirements.
- [x] Define inventory and stock conditions.
- [x] Define inventory transaction rules.
- [x] Define warehouse transfer behaviour.
- [x] Define product lifecycle.
- [x] Define initial user and permission requirements.
- [x] Set up the local development environment.
- [ ] Finalise ER diagram and relational database schema.

### Phase 1 — Core Backend

- Create the FastAPI application structure.
- Design and implement database models.
- Implement database connectivity.
- Implement product APIs.
- Implement warehouse APIs.
- Implement inventory APIs.
- Implement stock transaction APIs.
- Implement warehouse transfers.
- Add request validation and error handling.

### Phase 2 — Database Reliability and Security

- Implement authentication.
- Implement role-based access control.
- Add database migrations using Alembic.
- Implement reliable database transactions.
- Add concurrency protection for stock updates.
- Add pagination, filtering, and sorting.
- Implement automated tests using Pytest.
- Validate all important business constraints.

### Phase 3 — Advanced Backend Engineering

- Introduce Redis where caching provides measurable value.
- Implement rate limiting.
- Improve concurrent inventory update handling.
- Add detailed audit logging.
- Containerise the application using Docker.
- Deploy the application.
- Introduce structured logging and monitoring.
- Measure and improve performance.

### Future Possibilities

- Multi-product warehouse transfers.
- Pending transfer dispatch and receipt workflows.
- Advanced reporting and analytics.
- Supplier and customer management.
- Purchase and sales order management.
- Notifications and automated stock alerts.
- Multi-company support.
- Frontend application.

These are future possibilities, not commitments for V1.

## 8. Testing Strategy

Testing will focus on both normal operations and business-rule violations.

Important cases include:

- Duplicate SKU prevention, including different letter casing.
- Duplicate warehouse code prevention.
- Negative price and quantity rejection.
- Fractional quantity validation.
- Stock condition transitions.
- Insufficient stock rejection.
- Warehouse capacity validation.
- Capacity reduction below occupied capacity.
- Product discontinuation and archival restrictions.
- Warehouse deactivation restrictions.
- Atomic warehouse transfers.
- Concurrent stock updates.
- User permissions and authentication.
- Historical transaction integrity.

## 9. Project Structure

The application structure will evolve as development progresses.

An initial structure may look like:

```text
inventory-management-backend/
│
├── app/
│   ├── api/
│   ├── core/
│   ├── models/
│   ├── schemas/
│   ├── services/
│   └── main.py
│
├── tests/
│
├── docs/
│   ├── architecture/
│   ├── requirements/
│   └── development-diary/
│
├── alembic/
├── .env.example
├── .gitignore
├── README.md
└── requirements.txt
```

The exact structure will be finalised as implementation begins.

## 10. Current Project Status

**Requirements phase completed — ready for database design.**

The business requirements and major design decisions for the initial version have been established.

The next development milestone is to:

1. Create the Entity Relationship Diagram (ERD).
2. Identify primary keys and foreign keys.
3. Define table relationships and constraints.
4. Finalise the database schema.
5. Implement the initial PostgreSQL models and migrations.

The database design will be reviewed before beginning the core API implementation.

---

**Project:** Inventory Management Backend  
**Repository:** [Pm1410/inventory-management-backend](https://github.com/Pm1410/inventory-management-backend)  
**Language:** Python  
**Framework:** FastAPI  
**Database:** PostgreSQL