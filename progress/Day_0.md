# Day 0 — Preparation and Requirements Planning

**Date:** 23 December 2026  
**Phase:** Preparation and Planning  
**Development status:** No application code written.

## 1. What I Did Today

Today, I didn't write any application code. Instead, I focused on preparing the development environment and understanding the requirements of the project.

I checked the installed versions of Python and Git, verified my development environment, and confirmed that my PostgreSQL server was running correctly.

I also started planning the first version (V1) of our Inventory Management System.

One important thing I learned today is that backend development doesn't begin with writing code. Before implementing anything, we need to understand what we are building, what problems the application should solve, what features it needs, and how different components will work together.

We need to research the requirements, identify the important entities, establish business rules, and plan the implementation before moving forward.

## 2. Initial System Design and Requirements

Based on our current planning, we have established the following requirements for V1.

### Product and Warehouse Identification

Every product will have a unique identification code so that products can be distinguished even when they have identical names.

Similarly, every warehouse will have its own unique identification code.

The same product can be stored in multiple warehouses. In that case, the product code will remain the same, while the warehouse code will identify its storage location.

This approach will help us maintain accurate records and retrieve information without confusing products or their storage locations.

### Inventory and Storage Management

We will maintain inventory records containing the quantity of each product stored in each warehouse.

It is important to distinguish between the actual quantity of a product and the amount of warehouse space it occupies.

For the initial version, we will support different product measurement units, such as pieces, kilograms, litres, and boxes, where applicable.

We will also calculate warehouse storage consumption using a standardised storage position system.

Each product will have a predefined storage requirement. The required number of storage positions will be calculated using ceiling rounding so that fractional positions are always rounded upwards.

This will prevent different product types from sharing a partially occupied storage position and help maintain an organised warehouse.

In future versions, we can improve the precision and flexibility of warehouse storage management.

### Inventory Transaction History and Auditing

We will maintain a complete history of inventory changes so that the business can analyse stock movements and investigate suspicious activities or inventory discrepancies.

Every stock-changing operation will generate a transaction record containing information such as:

- The product affected.
- The warehouse involved.
- The quantity added or removed.
- The type of transaction.
- The date and time of the transaction.
- The user responsible for performing the operation.
- The reason for the transaction, where applicable.

Once a transaction has been completed, its historical record must not be edited or deleted.

If an employee makes a mistake, the correction will be recorded through a new transaction rather than modifying the original record.

This will preserve accountability and ensure that the inventory history remains reliable.

### Product Pricing and Historical Records

We will maintain both the purchase price and selling price of every product.

However, product prices can fluctuate over time. Therefore, we cannot rely only on the product's current price when analysing historical transactions.

For relevant purchase and sale transactions, we will record the actual price applicable at the time of that transaction.

This will allow us to understand how much a product was purchased or sold for at a particular point in time, even if its current price has changed.

### User Accountability

Every inventory transaction will record which user performed the operation.

This will allow us to identify who:

- Added stock.
- Removed stock.
- Transferred stock between warehouses.
- Corrected an inventory discrepancy.

Maintaining this information will help establish accountability and make it easier to investigate suspicious or unauthorised activities.

### Warehouse Transfers

When stock is transferred between two warehouses, we will create two linked inventory transaction records.

For example, if 10 units are transferred from Warehouse A to Warehouse B:

1. The first record will show a decrease of 10 units in Warehouse A.
2. The second record will show an increase of 10 units in Warehouse B.

Both records will share the same transfer reference ID so that they can be identified as parts of the same transfer operation.

Each individual transaction record will still have its own unique transaction ID.

Both changes must succeed together or fail together. We must never remove stock from one warehouse without successfully recording the corresponding addition to the other warehouse.

This approach will make warehouse transfers easier to track, audit, and analyse.

## 3. What I Learned Today

Today, I learned that planning is an important part of backend engineering.

Before writing application code, we need to understand the business requirements and identify the relationships between the different entities in the system.

I also learned that database design is not simply about storing information. We need to think about how the information will be connected, how it will be retrieved, how consistency will be maintained, and how the system will prevent invalid operations.

Another important lesson is that maintaining historical records is essential for systems that handle business-critical information.

## 4. Current Project Status

Today was entirely dedicated to preparation and requirements planning.

Completed:

- Verified the development environment.
- Checked Python and Git versions.
- Verified PostgreSQL availability.
- Established the initial project requirements.
- Identified the core system entities.
- Defined the initial inventory and warehouse management rules.
- Planned the transaction history and auditing approach.
- Established the initial technology stack.

Not yet completed:

- Database schema design.
- Backend project structure.
- FastAPI setup.
- Database integration.
- Application implementation.
- Automated testing.

## 5. Next Steps

The next milestone is to convert our requirements into an actual database design.

We will identify the tables, their fields, primary keys, foreign keys, relationships, and constraints before starting the implementation.

After reviewing the database design, we will begin building the backend incrementally.

**Day 0 takeaway:** A well-designed backend starts with understanding the problem and planning the data and business rules before writing the code.