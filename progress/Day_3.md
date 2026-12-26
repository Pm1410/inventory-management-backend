

# Day 3 — PostgreSQL Setup and Database Implementation

**Date:** 26 December 2026  
**Phase:** Database Implementation and Validation  
**Development status:** Database schema implemented and structurally verified. Backend application coding begins next.

## 1. What I Did Today

Today, I focused on moving from database design to actual database implementation.

My initial plan was to:

- Inspect the existing project.
- Review the available SQL schema files.
- Check the PostgreSQL installation and configuration.
- Prepare the database and application role.
- Execute the complete database schema.
- Verify the relationships, foreign keys, primary keys, and constraints.
- Save the completed work to GitHub.

For the first task, I inspected the existing project and checked its Git status. Everything appeared clean and up to date, so there was no need for major project restructuring.

I initially faced some issues while setting up PostgreSQL, but we successfully resolved them and prepared the PostgreSQL environment for the project.

One important decision emerged during database implementation. I noticed that although we allowed authorised users to override transaction timestamps and prices, we weren't maintaining a dedicated record of who authorised those changes and what the original values were.

Since this information is essential for accountability, we decided to introduce an additional audit table.

## 2. PostgreSQL Setup and Database Implementation

### Database and Application Role

We prepared PostgreSQL for the project and established a dedicated database and application role.

The application will connect to PostgreSQL using its own database credentials rather than using the PostgreSQL administrator account.

This separation is important because the application should have only the database privileges it needs.

We also verified that the intended PostgreSQL version was running and successfully connected to the newly created database.

### Database Schema Implementation

After finalising the initial database design, we executed the SQL files to create the complete database structure.

Our schema includes tables for:

- Company settings.
- Users and roles.
- Permissions and role assignments.
- Products.
- Warehouses.
- Current inventory balances.
- Inventory operations.
- Inventory transactions.
- Warehouse transfers.
- Product price history.

We executed the schema inside a single database transaction so that a failure during schema creation would not leave behind a partially created database structure.

### Transaction Override Audit Mechanism

During implementation, I identified an important gap in our original design.

We were allowing authorised users to override transaction prices and timestamps, but we weren't maintaining a dedicated audit record containing the original values, overridden values, reasons, and authorising user.

To address this, we introduced a new table:

`inventory_transaction_overrides`

This table maintains the audit information associated with authorised transaction overrides.

It supports three possibilities:

1. Only the transaction price is overridden.
2. Only the transaction timestamp is overridden.
3. Both the price and timestamp are overridden.

The table maintains the original and overridden values, separate reasons for each type of override, the user responsible for authorising the change, and the audit record creation timestamp.

We also established a one-to-zero-or-one relationship between inventory transactions and their override records.

If neither value is overridden, no audit record is created.

Importantly, the transaction and its override audit record must be inserted within the same database transaction. This ensures that we never create an override record without its corresponding transaction or a transaction without its required override audit record.

We also introduced a separate `recorded_at` timestamp in the `inventory_transactions` table.

This gives us two distinct timestamps:

- `transaction_at`: When the inventory movement is considered to have happened.
- `recorded_at`: When the transaction was actually recorded in the database.

Finally, we introduced database triggers to prevent ordinary UPDATE and DELETE operations on the transaction and override-history tables.

For V1, we are deliberately avoiding a large, general-purpose auditing framework. Instead, we are maintaining the specific historical information required by our current business rules.

## 3. Database Integrity and Verification

One of the most important tasks today was verifying that all the database tables were correctly connected.

A database schema can execute successfully while still containing incorrect or missing relationships. Therefore, simply creating the tables was not enough.

We ran verification queries against PostgreSQL's system catalogues to inspect the actual database structure.

The following checks were completed successfully:

| Verification | Result |
|---|---:|
| Total database tables | 14 |
| Foreign keys | 19 |
| Immutable trigger event entries | 4 |
| `recorded_at` column | Verified |
| `transaction_at` column | Verified |

We also inspected the foreign-key relationships to confirm that the new override table correctly references both `inventory_transactions` and `users`.

The immutable-history triggers were also verified for both UPDATE and DELETE operations on the two relevant tables.

All the verification queries returned the expected results.

This confirms that the database objects and structural relationships were created successfully. Application-level business rules, concurrency behaviour, and complete transaction workflows will still need to be tested while building the backend.

## 4. What I Learned Today

Today, I learned that successfully executing SQL files does not necessarily mean that a database is correctly designed or implemented.

We must verify the actual database structure, including its primary keys, foreign keys, constraints, indexes, and triggers.

I also learned the importance of maintaining a distinction between business-effective timestamps and database-recorded timestamps.

Another important lesson was that auditability should be considered while designing the database, rather than being added as an afterthought.

Finally, I gained practical experience setting up PostgreSQL, creating a dedicated application role, executing schema files transactionally, and inspecting database metadata to verify structural integrity.

## 5. Current Project Status

Today, we completed the initial database implementation and structural verification.

**Completed:**

- Inspected the existing project and Git status.
- Reviewed the available SQL schema files.
- Resolved PostgreSQL setup issues.
- Prepared the PostgreSQL database and application role.
- Executed the database schema.
- Introduced the transaction override audit table.
- Added the `recorded_at` timestamp.
- Implemented immutable-history triggers for transactions and override records.
- Verified all 14 tables.
- Verified all 19 foreign keys.
- Verified the expected triggers and timestamp columns.
- Updated the database design documentation.

**Not yet completed:**

- FastAPI application setup.
- SQLAlchemy model implementation.
- Alembic migration management.
- Database connection through the backend.
- API endpoint implementation.
- Service-layer business logic.
- Automated integration and concurrency testing.

## 6. Next Steps

From today onwards, we are finally moving towards actual backend coding.

The major requirements and initial database design decisions for V1 have been discussed and implemented. We will not unnecessarily reopen settled decisions.

Instead, as we start implementing the application, we will make additional decisions whenever we encounter something that genuinely requires them.

The next milestone is to:

1. Finalise and commit the database schema and documentation to GitHub.
2. Establish the FastAPI project structure.
3. Configure application settings and environment variables.
4. Connect FastAPI to PostgreSQL.
5. Introduce SQLAlchemy and Alembic.
6. Start implementing the first API endpoints.

**Day 3 takeaway:** Database implementation is not just about creating tables. It is about ensuring that the relationships, constraints, and historical records form a reliable foundation for the application we are going to build.

