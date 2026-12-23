# Inventory Management Backend

A scalable backend system for managing products, warehouses, inventory levels, storage capacity, and stock transactions across multiple locations.

**Technology:** Python · FastAPI · PostgreSQL

**Project status:** Requirements finalised; database design and implementation next.

---

## 1. Project Overview

The Inventory Management Backend is a B2B inventory management system designed to help businesses maintain accurate records of their products, available stock, warehouse capacity, and inventory movements.

Businesses that purchase, manufacture, store, or sell physical goods often need to manage large amounts of inventory information. Maintaining these records manually can be time-consuming, difficult to track, and vulnerable to human errors.

This project aims to provide a centralised system where authorised employees can manage inventory across multiple warehouses, monitor storage utilisation, track stock changes, and maintain a reliable history of every inventory transaction.

The initial focus is building a reliable backend with well-defined business logic, database integrity, and REST APIs. A frontend application may be developed after the backend reaches a stable stage.

## 2. Project Objectives

The primary objectives are:

- Maintain a centralised record of products and their information.
- Manage multiple warehouses using unique identifiers.
- Track product quantities separately across different warehouses.
- Maintain purchase and selling prices for products.
- Support different product measurement units.
- Calculate storage requirements for products.
- Monitor occupied and available warehouse capacity.
- Record every inventory addition, removal, adjustment, and transfer.
- Identify the employee responsible for every transaction.
- Prevent invalid inventory operations, including negative stock.
- Maintain an accurate and traceable transaction history.
- Provide APIs through which frontend applications can interact with the backend.
- Build a foundation that can support future scalability and advanced inventory operations.

## 3. Target Users

The system is intended for businesses that manage physical inventory, including:

- Manufacturing businesses.
- Wholesale and distribution businesses.
- Retail businesses.
- Businesses managing raw materials and finished goods.
- Businesses operating across multiple warehouses.

The primary users will be employees responsible for inventory management, warehouse operations, and stock monitoring.

Different users may eventually have different permissions depending on their responsibilities.

## 4. Technology Stack

### Initial technology choices

| Component | Technology |
|---|---|
| Programming language | Python |
| Backend framework | FastAPI |
| Database | PostgreSQL 16 |
| API architecture | REST |
| Version control | Git |
| Repository hosting | GitHub |

### Planned technologies

| Component | Planned technology |
|---|---|
| Database interaction | SQLAlchemy |
| Database migrations | Alembic |
| Authentication | To be selected |
| Caching | Redis |
| Automated testing | Pytest |
| Containerisation | Docker |
| API documentation | FastAPI OpenAPI documentation |
| Deployment | To be decided |
| Monitoring and logging | To be decided |

Technologies will be introduced when they become necessary rather than adding unnecessary complexity at the beginning.

---

# 5. Core System Entities

The initial system will be designed around four primary entities.

## 5.1 Product

Represents an individual product managed by the business.

### Proposed fields

| Field | Description |
|---|---|
| Product ID / SKU | Unique product identifier |
| Name | Product name |
| Description | Additional product information |
| Purchase price | Price at which the business purchases the product |
| Selling price | Current selling price |
| Quantity unit | Unit used to measure product quantity |
| Storage requirement | Storage positions consumed per product unit |
| Created at | Product creation timestamp |
| Updated at | Last modification timestamp |

### Requirements

- Every product must have a unique identifier.
- Two products may have the same name.
- Products must be distinguishable using their unique identifiers.
- Every product must have a defined quantity measurement unit.
- Purchase and selling prices must be maintained separately.
- Storage requirements must be defined for each product.
- Product prices may change over time.
- Historical transactions must preserve the actual price applicable to that transaction rather than relying on the product's current price.

### SKU

SKU stands for Stock Keeping Unit. It is a business-defined identifier used to identify and track a product.

Example:

- `KB-MECH-001`
- `MOUSE-WL-001`
- `MON-24-001`

Whether SKU will directly serve as the database primary key or be a separate unique field will be decided during database schema design.

## 5.2 Warehouse

Represents a physical location where products are stored.

### Proposed fields

| Field | Description |
|---|---|
| Warehouse ID / Code | Unique warehouse identifier |
| Name | Warehouse name |
| Maximum capacity | Maximum available storage positions |
| Created at | Warehouse creation timestamp |
| Updated at | Last modification timestamp |

### Requirements

- Every warehouse must have a unique identifier.
- Multiple warehouses can store the same product.
- Warehouse capacity will be measured in standardised storage positions.
- Warehouse capacity must not be exceeded.
- Occupied and available storage capacity must be calculated from inventory records.

## 5.3 Inventory

Represents the current quantity of a particular product at a particular warehouse.

### Proposed fields

| Field | Description |
|---|---|
| Inventory ID | Unique inventory record identifier |
| Product ID | Reference to the product |
| Warehouse ID | Reference to the warehouse |
| Quantity | Current available product quantity |
| Created at | Record creation timestamp |
| Updated at | Last modification timestamp |

### Requirements

- Inventory connects products and warehouses.
- A product can exist in multiple warehouses.
- A warehouse can store multiple products.
- Each product-and-warehouse combination should have only one current inventory record.
- Inventory quantity cannot be negative.
- Inventory quantity can be zero.
- Quantity must follow the measurement unit defined for the product.
- Fractional quantities must be supported where applicable.
- Total product stock across warehouses can be calculated by combining the relevant inventory records.

Example:

| Product | Warehouse | Quantity |
|---|---|---:|
| PRD-001 | WH-001 | 50 |
| PRD-001 | WH-002 | 20 |
| PRD-002 | WH-001 | 15 |

Total available stock of PRD-001 = 70 pieces.

## 5.4 Inventory Transaction

Represents an individual event that changes inventory.

Every completed inventory operation must be recorded.

### Proposed fields

| Field | Description |
|---|---|
| Transaction ID | Unique transaction identifier |
| Product ID | Product affected |
| Warehouse ID | Warehouse affected |
| Quantity change | Positive or negative stock movement |
| Transaction type | Purchase, sale, adjustment, transfer, etc. |
| Created by | User who performed the transaction |
| Reason | Explanation for the inventory change |
| Timestamp | Time at which the transaction occurred |
| Transfer reference | Links the two records of a warehouse transfer, when applicable |
| Transaction price | Actual applicable purchase or selling price, when relevant |

### Requirements

- Every stock-changing operation must create a transaction record.
- Every transaction must identify the responsible user.
- A reason must be provided for relevant stock changes.
- Transaction timestamps must be recorded.
- Completed transaction records must not be edited or deleted.
- Mistakes must be corrected using new corrective transactions rather than modifying historical records.
- Transaction history must allow the business to investigate stock discrepancies and suspicious activities.
- Warehouse transfers must create two linked transaction records.

---

# 6. Inventory Quantity and Measurement Units

Products can have different measurement units depending on their nature.

Examples:

| Product | Measurement unit | Example quantity |
|---|---|---:|
| Mechanical Keyboard | Pieces | 250 |
| Steel Rod | Kilograms | 500.5 |
| Cooking Oil | Litres | 120.75 |
| Packaging Material | Boxes | 80 |

### Requirements

- Every product must have a defined measurement unit.
- Inventory quantities must use the product's defined unit.
- Fractional quantities must be supported where applicable.
- Whole-number quantities must be enforced for indivisible products.
- Stock transactions must use the same measurement unit as the product.
- Appropriate numeric database types must be used to avoid precision errors.

Inventory quantity and warehouse storage consumption are two different measurements and must never be confused.

---

# 7. Warehouse Storage and Capacity Management

One of the important features of this system is the ability to track both the actual inventory quantity and the warehouse space occupied by that inventory.

A business needs to know:

1. How many products it owns.
2. How much storage capacity those products consume.
3. How much storage capacity remains available.

These are separate measurements.

## 7.1 Storage requirement per product

Every product will have a predefined storage requirement representing the fraction of a standardised storage position consumed by one unit of that product.

Examples:

| Product | Storage requirement per unit |
|---|---:|
| Mechanical Keyboard | 0.02 positions |
| Monitor | 0.10 positions |
| Large Equipment | 1.00 position |

For the initial version, storage requirements will be fixed per product.

## 7.2 Ceiling-based storage calculation

Storage positions must always be whole numbers.

A fractional storage position cannot be shared between different product types because products will be organised separately to make identification, storage, and retrieval easier.

Therefore, the system will use the mathematical ceiling function to calculate required storage positions.

**Formula:**

Positions Required = CEILING(Inventory Quantity × Storage Requirement per Unit)

The result is always rounded upwards to the next integer whenever a fractional result exists.

### Example

Suppose one mechanical keyboard consumes 0.02 storage positions.

| Quantity | Raw calculation | Positions required |
|---:|---:|---:|
| 50 | 1.00 | 1 |
| 60 | 1.20 | 2 |
| 70 | 1.40 | 2 |
| 75 | 1.50 | 2 |
| 100 | 2.00 | 2 |
| 125 | 2.50 | 3 |
| 150 | 3.00 | 3 |

### Important storage rules

- Storage requirements are defined per product unit.
- Storage consumption is calculated separately for each product at each warehouse.
- Each product type receives its own storage allocation.
- Different product types cannot share a partially occupied storage position.
- Storage positions must always be non-negative integers.
- Storage calculations must use decimal arithmetic to avoid floating-point precision errors.
- Storage occupancy must be recalculated when inventory quantity changes.

## 7.3 Warehouse capacity calculation

Warehouse capacity is measured in standardised storage positions.

Example:

| Field | Value |
|---|---:|
| Warehouse code | WH-001 |
| Maximum capacity | 100 positions |
| Occupied capacity | 27 positions |
| Available capacity | 73 positions |

**Occupied capacity:**

Occupied Capacity = Sum of the Required Positions for Each Product in the Warehouse.

**Available capacity:**

Available Capacity = Maximum Capacity − Occupied Capacity.

### Important requirements

- Every warehouse must have a maximum storage capacity.
- Occupied capacity must be calculated from inventory records.
- Available capacity must never become negative.
- Stock additions and transfers must respect destination warehouse capacity.
- Storage capacity must be recalculated when inventory changes.

For the initial version, occupied capacity will be calculated rather than independently maintained as an ordinary inventory value. This reduces the risk of inconsistencies between stock quantities and storage utilisation.

---

# 8. Inventory Management Business Rules

The following rules define the expected behaviour of the system.

## 8.1 Product identification

- Product identifiers must be unique.
- Product names do not need to be unique.
- Products must be identifiable independently of their warehouse location.

## 8.2 Stock management

- Inventory quantities must never become negative.
- Stock additions increase inventory quantity.
- Stock removals decrease inventory quantity.
- The system must reject operations that would result in insufficient stock.
- Inventory changes must be recorded in transaction history.
- Inventory quantities must follow the product's defined measurement unit.

## 8.3 Warehouse management

- Every warehouse must have a unique code.
- Multiple warehouses may store the same product.
- Warehouse capacity must be respected.
- Different product types must receive separate storage allocations.

## 8.4 Warehouse transfers

A warehouse transfer will generate two linked inventory transaction records:

1. A negative stock movement at the source warehouse.
2. A positive stock movement at the destination warehouse.

Both records must share a transfer reference.

Example: transferring 10 keyboards from WH-001 to WH-002.

| Warehouse | Quantity change |
|---|---:|
| WH-001 | -10 |
| WH-002 | +10 |

### Critical rules

- Both inventory changes must succeed together or fail together.
- The system must never remove stock from the source without successfully recording the corresponding addition at the destination.
- The transfer must be rejected if the source warehouse has insufficient stock.
- The transfer must be rejected if the destination warehouse does not have sufficient storage capacity.
- Partial transfers will not happen automatically in the initial version.

## 8.5 Transaction integrity

- Completed transactions are immutable.
- Every transaction must identify its creator.
- Relevant transactions must contain a reason.
- Stock changes and their transaction records must be handled consistently.
- Database transactions will be used to prevent incomplete operations.

---

# 9. Core Inventory Operations

The initial inventory engine will support five primary stock-changing operations.

| Operation | Description | Stock effect |
|---|---|---|
| Opening stock | Enter initial inventory into the system | Increase |
| Purchase / Receiving | Record physically received stock | Increase |
| Sale / Dispatch | Record stock leaving the warehouse | Decrease |
| Warehouse transfer | Move stock between warehouses | Decrease at source, increase at destination |
| Stock adjustment | Correct stock after physical counting, damage, or discrepancies | Increase or decrease |

The initial version will focus on inventory operations rather than building a complete purchase order or sales order management platform.

---

# 10. Planned Application Architecture

The initial architecture will follow a layered backend structure.

```text
              Frontend Application
                      |
                      | HTTP Requests
                      v
                 FastAPI Backend
                      |
             API / Request Validation
                      |
                      v
              Business Logic Layer
                      |
                      v
               Database Layer
                      |
                      v
                 PostgreSQL
```

### Responsibilities

**Frontend**

- Provides the user interface.
- Sends requests to backend APIs.
- Displays information and operation results.

**FastAPI backend**

- Receives HTTP requests.
- Validates incoming data.
- Applies business rules.
- Handles authentication and permissions when implemented.
- Coordinates database operations.
- Returns appropriate HTTP responses.

**PostgreSQL**

- Stores products, warehouses, inventory, users, and transaction records.
- Enforces database constraints.
- Maintains relationships between entities.
- Provides reliable data persistence.

The frontend will communicate with the backend through APIs. It will not directly access the PostgreSQL database.

---

# 11. Development Roadmap

Development will happen incrementally. Each phase will build on the previous one.

## Phase 0 — Requirements and Initial Setup

- [x] Create GitHub repository.
- [x] Initialise local Git repository.
- [x] Connect local repository to GitHub.
- [x] Set up Python virtual environment.
- [x] Install and verify PostgreSQL.
- [x] Identify core entities.
- [x] Establish initial inventory business rules.
- [x] Define product pricing requirements.
- [x] Define warehouse capacity requirements.
- [x] Define inventory transaction requirements.
- [x] Define quantity measurement requirements.
- [x] Define ceiling-based storage calculation.
- [x] Document initial requirements.
- [ ] Design database schema.
- [ ] Review entity relationships and database constraints.

## Phase 1 — Basic Backend Functionality

Planned features:

- Product creation, retrieval, updating, and deletion where appropriate.
- Warehouse creation and management.
- Inventory record management.
- Stock addition and removal.
- Inventory transaction recording.
- Warehouse transfer functionality.
- Storage capacity calculation.
- Basic REST APIs.
- Input validation and business-rule enforcement.

## Phase 2 — Database Integration and Reliability

Planned features:

- PostgreSQL integration.
- SQLAlchemy models and database interaction.
- Alembic database migrations.
- User registration and authentication.
- Role-based permissions.
- Database transactions for stock operations.
- Prevention of invalid inventory updates.
- Pagination and filtering.
- Automated tests.

## Phase 3 — Advanced Backend Engineering

Planned features:

- Redis caching.
- API rate limiting.
- Safe concurrent inventory updates.
- Improved warehouse transfer handling.
- Audit logging.
- Docker containerisation.
- Deployment.
- Monitoring and error logging.
- Performance improvements.

## Future Possibilities

These features may be considered after the core inventory system becomes stable:

- Purchase order management.
- Sales order management.
- Supplier management.
- Customer management.
- Returns and damaged goods workflows.
- Low-stock alerts.
- Advanced warehouse capacity optimisation.
- Warehouse zones and individual storage position identification.
- Inventory reports and analytics.
- Frontend application.
- Multi-business support.

These are potential extensions, not confirmed initial-version requirements.

---

# 12. Important Engineering Considerations

The following areas will require particular attention during implementation.

### Database integrity

- Appropriate primary and foreign keys.
- Unique constraints.
- Product and warehouse relationships.
- Non-negative inventory quantities.
- Valid storage capacity calculations.
- Immutable transaction history.

### Concurrent inventory operations

Two employees might attempt to sell or transfer the same stock simultaneously.

The system must prevent both operations from independently using the same available quantity.

This will require appropriate database transaction and concurrency-control mechanisms.

### Atomic warehouse transfers

Both sides of a warehouse transfer must be committed together or rolled back together.

### Price history

Product prices may change. Historical purchase and sale records must retain their actual transaction prices.

### Storage calculation accuracy

Storage calculations must use appropriate decimal arithmetic and ceiling rounding. The system must not allow different product types to consume the same storage position.

### Security and permissions

Only authorised users should be able to perform inventory operations. Every stock-changing operation must be attributable to the responsible user.

---

# 13. Remaining Design Considerations

The core requirements have been established, but some implementation details still need to be finalised.

1. **Product lifecycle:** Should products be permanently deleted or marked inactive when no longer used?
2. **Transaction categories:** Finalise the supported transaction types and their required fields.
3. **User permissions:** Define employee, warehouse manager, and administrator responsibilities.
4. **Opening inventory:** Define how initial stock is entered into the system.
5. **Transaction pricing:** Define how actual purchase and selling prices are captured for individual transactions.
6. **Storage requirement changes:** Define how existing inventory is handled when a product's storage requirement changes.
7. **Transfer lifecycle:** Decide whether dispatch and physical receipt need separate statuses in a future version.
8. **Storage allocation:** Decide whether warehouse zones and individual position IDs are needed in a later version.

These details will be resolved as the relevant features are designed.

---

# 14. Current Project Status

**Current stage:** Requirements finalised; database design is the next milestone.

The repository and development environment have been established. The core business requirements, domain entities, inventory rules, quantity measurements, and storage-capacity calculation have been documented.

Application implementation has not yet started.

### Immediate next steps

1. Design the PostgreSQL database schema.
2. Define primary keys, foreign keys, constraints, and relationships.
3. Finalise the remaining domain details relevant to the first implementation.
4. Create the initial backend project structure.
5. Begin implementing the first feature incrementally.

---

# 15. Project Philosophy

This project is intended to be developed as a practical backend engineering project rather than simply an application assembled from tutorials.

The focus is on understanding the engineering decisions behind the implementation, including:

- Database design.
- API design.
- Business logic.
- Data integrity.
- Authentication and authorisation.
- Transactions and concurrency.
- Testing.
- Performance and scalability.
- Deployment and monitoring.

Features will be implemented incrementally, with each stage designed, developed, tested, reviewed, and documented before moving forward.

The objective is to build a reliable, maintainable backend while developing practical software engineering skills.

---

**Repository:** https://github.com/Pm1410/inventory-management-backend

**Initial technology stack:** Python · FastAPI · PostgreSQL

**Development approach:** Project-first, incremental implementation, testing, code review, and documentation.