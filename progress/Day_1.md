# Day 1 — Database Design and Requirements Finalisation

**Date:** 24 December 2026  
**Phase:** Requirements Analysis and Database Design  
**Development status:** Database design and initial ERD completed. No application code written.

## 1. What I Did Today

Today was Day 1 of the project. Initially, I planned to start writing application code, but I realised that several important questions about the database structure and business logic still needed to be resolved.

On Day 0, we established the initial strategy and requirements for the Inventory Management System. Today, we focused on converting those requirements into an actual database design.

We discussed the main database entities, their relationships, primary keys, foreign keys, constraints, inventory management rules, transaction history, and user permissions.

Although I initially expected to start coding today, I learned that starting implementation without resolving these design decisions could lead to unnecessary changes and complications later.

## 2. Important Database Design Decisions

### 2.1 Product Identification: Separate ID and SKU

One of the first major questions was whether we should use the SKU as the primary key or create a separate internal ID and maintain the SKU as a unique attribute.

Initially, I assumed that an SKU was a universal product identification code provided by the manufacturer and that it would remain unchanged.

However, I learned that an SKU is generally created and managed by the business itself. It can be changed according to the company's requirements.

If we used the SKU as the primary key, changing it could affect foreign-key references across multiple tables.

Therefore, we decided to use:

- A separate, internally generated ID as the product's primary key.
- An SKU as a unique business identifier.

The SKU will have case-insensitive uniqueness, while the internal ID will remain unchanged even if the SKU is updated.

This will make the database more flexible and reduce the impact of future changes to business identifiers.

### 2.2 Product Lifecycle and Stock Movement Controls

We discussed an important distinction between deactivating a product and restricting its stock movement.

A product may need to stop receiving new stock while the company still wants to sell its existing inventory.

Similarly, a company might temporarily stop outgoing stock movements while continuing to receive incoming stock.

Therefore, we decided to maintain three independent controls:

- **Allow incoming:** Determines whether new stock can be received through normal supplier purchases.
- **Allow outgoing:** Determines whether stock can be dispatched through normal sales.
- **Product status:** Determines the overall lifecycle state of the product.

The product status will have three states:

1. Active
2. Discontinued
3. Archived

These controls will not automatically change one another.

For example, a discontinued product can still have outgoing stock enabled so that the business can sell its remaining inventory.

Warehouse activation will be managed independently. An inactive warehouse cannot participate in normal stock operations, and its stock must be cleared before deactivation.

Important changes to these controls will require appropriate permissions.

## 3. Inventory and Warehouse Database Design

### 3.1 Warehouse Management

Each warehouse will have:

- A unique internal ID.
- A unique warehouse code.
- A name and location.
- A maximum storage capacity.
- An active/inactive status.

Warehouse codes will be business identifiers, while internal IDs will be used for database relationships.

We also discussed warehouse deactivation and established that inactive warehouses must not participate in normal stock operations. Historical records must remain available.

### 3.2 Inventory Records

The inventory table will represent the current stock available in each warehouse.

It will not store the complete transaction history. Its primary responsibility is to maintain the latest stock balance.

Each inventory record will reference:

- Product ID.
- Warehouse ID.
- Stock condition.
- Current quantity.

We will maintain separate stock balances for different conditions:

- Saleable.
- Awaiting inspection.
- Damaged.
- Expired.

Therefore, the uniqueness constraint will be based on the combination of product ID, warehouse ID and stock condition.

We also decided that zero-stock records must not be deleted. Even when the quantity becomes zero, the inventory record will remain available for historical consistency and future stock movements.

### 3.3 Product Quantities and Storage Capacity

One important concept we discussed was the difference between product quantity and warehouse storage consumption.

Products can be measured using different units, depending on their nature.

Examples include:

- Pieces.
- Kilograms.
- Grams.
- Litres.
- Boxes.
- Metres.

However, warehouse storage consumption will be calculated independently using standardised storage positions.

Every product will have a predefined storage requirement per unit.

The number of occupied storage positions will be calculated using ceiling rounding.

For example, if a product occupies 0.02 storage positions per unit and the warehouse contains 150 units:

Storage consumption = CEIL(150 × 0.02) = 3 positions.

We also clarified that quantities across different stock conditions must first be aggregated for the same product and warehouse before applying ceiling rounding.

This will help us calculate warehouse capacity consistently.

### 3.4 Negative Inventory

We decided that negative inventory must never be allowed.

Before performing any stock-reducing operation, the backend must verify that sufficient stock is available.

This validation must also account for concurrent requests so that two employees cannot simultaneously remove more stock than the warehouse actually contains.

## 4. Inventory Operations and Transactions

This was one of the most important parts of today's database design discussion.

Initially, I understood inventory operations and inventory transactions as similar concepts. However, we established that they have different responsibilities.

### 4.1 Inventory Table

The inventory table stores only the current stock balance.

It answers questions such as:

- How many keyboards are currently available in Warehouse A?
- How many monitors are awaiting inspection in Warehouse B?
- How much damaged stock is present in a particular warehouse?

It does not describe how or when those balances were created.

### 4.2 Inventory Operations

The inventory operations table represents the overall business operation.

It will store information such as:

- Operation ID.
- Operation type.
- User who initiated the operation.
- Reason for performing the operation.
- Operation timestamp.

An important point is that one operation can involve multiple products and multiple warehouses.

For example, a single warehouse transfer operation might move several products between three different warehouses.

The operation ID will connect all the individual transactions generated by that business event.

### 4.3 Inventory Transactions

The inventory transactions table will record the actual stock changes.

Each transaction will represent an individual change to a particular inventory balance.

It will contain information such as:

- Transaction ID.
- Operation ID.
- Inventory ID.
- Quantity changed.
- Applicable unit price.
- Transaction timestamp.
- Reference to an original transaction when required.

The quantity change will be signed:

- Positive values represent stock increases.
- Negative values represent stock decreases.

Purchase and sale transactions will preserve their actual transaction-time prices rather than relying on the product's current price.

The transaction history will be immutable. If an employee makes a mistake, the correction must be recorded through a new corrective transaction rather than modifying the original record.

Every operation will also identify the responsible user, allowing us to trace individual stock movements back to the person who initiated them.

### 4.4 Transaction Types

We identified the major operation types required for V1:

- Opening stock.
- Purchase receipt.
- Sale dispatch.
- Customer return.
- Warehouse transfer.
- Stock adjustment.
- Condition change.
- Write-off.
- Promotional issue.

Promotional stock will be recorded separately from ordinary sales so that we can distinguish free promotional distributions from normal customer sales.

We can introduce additional operation types in future versions when new business requirements arise.

### 4.5 Atomic Operations

We also established how an operation must be completed.

In V1, every operation will be completed atomically.

This means that the operation header, all required transaction records and the corresponding inventory balance updates must succeed together.

If any part fails, the entire database transaction must roll back.

We will not introduce pending or partially completed operation records in V1.

This approach will prevent incomplete stock movements and inconsistencies between inventory balances and transaction history.

## 5. Warehouse Transfers

Warehouse transfers received additional attention because they can involve multiple products and warehouses.

We decided to introduce a dedicated `warehouse_transfer_lines` table.

Each transfer line will identify:

- The operation ID.
- The source inventory record.
- The destination inventory record.
- The quantity being transferred.

For every transfer line, the system will generate two linked inventory transactions:

1. A negative quantity change in the source warehouse.
2. A positive quantity change in the destination warehouse.

Both transactions must be completed together.

We will also support partial transfers. If the requested quantity cannot be transferred completely, the employee must explicitly request a smaller quantity.

The transfer history will remain available even after the transfer has been completed.

## 6. User Management and Permissions

We decided to implement email-based authentication using secure password hashing and token-based authentication.

The initial system will support three predefined roles:

- Admin.
- Manager.
- Employee.

However, the permission system will be flexible enough to support additional roles in the future.

We will use role-based access control with individual permissions.

For example:

- Product creation and modification.
- Warehouse management.
- Inventory viewing.
- Stock adjustments.
- Warehouse transfers.
- User management.
- Role and permission management.

A user may have multiple roles, and their effective permissions will be the combination of permissions assigned through those roles.

User records will not be deleted when an employee leaves the organisation. Instead, their account will be deactivated so that historical operations remain associated with the original user.

Automated operations will use a designated system account rather than an ordinary employee account.

## 7. Product Pricing and Historical Records

We decided to maintain both purchase and selling prices in the product table.

However, these prices can change over time.

Therefore, we will introduce a separate `product_price_history` table.

Whenever the purchase or selling price changes, the system will record:

- Product ID.
- Type of price changed.
- Previous price.
- New price.
- User responsible for the change.
- Timestamp.

Additionally, actual purchase and sale prices will be preserved in their respective inventory transaction records.

This will allow us to distinguish between a product's current price and the price applicable to a historical transaction.

## 8. Customer Returns and Stock Conditions

Customer returns will not automatically become saleable inventory.

A returned product must first enter the inspection category.

After inspection, authorised employees can move it into an appropriate condition:

- Saleable.
- Damaged.
- Expired.

We will maintain explicit rules for permitted condition transitions instead of allowing unrestricted movement between all conditions.

Whenever a condition changes, the system will create corresponding negative and positive inventory transaction records.

If the original sale is identifiable, the return must reference it. If it cannot be identified, an authorised Manager/Admin exception with a mandatory explanation will be required.

## 9. Final Database Architecture

By the end of today's discussion, we completed the initial ERD and established the responsibilities of the main database tables.

The V1 database design contains 13 tables:

### Core inventory tables

1. `products`
2. `warehouses`
3. `inventory`

### Operations and transaction tables

4. `inventory_operations`
5. `inventory_transactions`
6. `warehouse_transfer_lines`

### Pricing and auditing

7. `product_price_history`

### Authentication and permissions

8. `users`
9. `roles`
10. `permissions`
11. `user_roles`
12. `role_permissions`

### Company configuration

13. `company_settings`

The database will use PostgreSQL, with UUID-based internal identifiers, foreign keys, unique constraints and appropriate indexes.

The design will also use database transactions and locking where necessary to protect inventory consistency and warehouse capacity.

## 10. What I Learned Today

Today, I learned that database design requires much more than identifying tables and assigning columns.

We need to understand the responsibilities of each table and ensure that the relationships between them correctly represent the real-world business processes.

The most important distinction I learned today was between:

- Current inventory balances.
- Business operations.
- Individual inventory transactions.

Although these three concepts are closely related, they serve completely different purposes.

I also learned about the importance of immutable transaction history, atomic database operations, foreign-key relationships, role-based permissions, and concurrency protection.

Another important lesson was that a good database design should account for future changes without introducing unnecessary complexity into the initial version.

## 11. Current Project Status

**Completed today:**

- Reviewed and finalised the major product requirements.
- Decided on separate internal IDs and business identifiers.
- Defined product lifecycle and stock movement controls.
- Finalised the main warehouse and inventory concepts.
- Defined stock conditions and storage capacity calculations.
- Established inventory operation and transaction responsibilities.
- Designed the warehouse transfer structure.
- Defined the initial authentication and permission architecture.
- Planned product price history and transaction-time pricing.
- Established customer return and stock condition rules.
- Completed the initial V1 ERD.
- Finalised the initial database architecture.

**Not yet completed:**

- Detailed database schema validation.
- PostgreSQL application database and user creation.
- FastAPI project setup.
- SQLAlchemy model implementation.
- Alembic migration setup.
- Database integration.
- API development.
- Automated testing.

## 12. Next Steps

The next milestone is to review the final ERD and validate the detailed schema.

We need to verify every table's columns, data types, constraints, foreign-key deletion policies and indexes.

After that, we can create the PostgreSQL application database, configure the backend project structure and begin implementing the database models.

**Day 1 takeaway:** Understanding the difference between current data, business operations and historical transactions is fundamental to designing a reliable inventory management system. A well-planned database makes the implementation easier to maintain, extend and scale.