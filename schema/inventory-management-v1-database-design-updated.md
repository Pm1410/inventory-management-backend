# Inventory Management Backend --- V1 Database Design

**Status:** Implemented and structurally verified in PostgreSQL 16\
**Version:** V1\
**Last updated:** 25 December 2026\
**Purpose:** A durable reference for the V1 database schema, entity
relationships, constraints, and business rules.

> **Implementation status:** The V1 schema has been created in the PostgreSQL 16
> `inventory_management` database and the structural verification queries passed.
> The installed schema contains 14 tables, 19 foreign keys, and the expected
> immutable-history triggers on `inventory_transactions` and
> `inventory_transaction_overrides`. This confirms schema creation and the
> inspected database objects; service-level business rules, concurrency behaviour,
> and end-to-end transaction workflows still require application tests.

------------------------------------------------------------------------

## 1. System scope and design principles

V1 is a single-company inventory management backend. It manages
products, warehouses, stock balances, stock movements, user access, and
audit history.

Core principles:

1.  **Stable internal identities:** Use UUID primary keys for business
    entities. SKU and warehouse code are changeable business
    identifiers, not primary keys.
2.  **Current state versus history:** `inventory` stores current
    balances. `inventory_operations` describes business events.
    `inventory_transactions` records individual stock movements.
3.  **Immutable history:** Operations, transactions, transfer lines, and
    price-history records are retained. Corrections are represented by
    new records, not edits to historical records.
4.  **Atomic stock operations:** Ledger inserts and current-balance
    updates happen in one database transaction. A failure rolls back the
    entire operation.
5.  **Permission-based access:** Application endpoints check
    permissions, not hardcoded role names.
6.  **Soft deactivation:** Users and warehouses are deactivated;
    products can be discontinued or archived. Historical records are
    retained.
7.  **Exact numeric quantities and prices:** Use PostgreSQL `NUMERIC`,
    not floating-point types.
8.  **Concurrency safety:** Stock and capacity validations must be
    protected against concurrent operations using a consistent locking
    protocol.

## 2. Table inventory

The current V1 design contains 14 tables.

  ---------------------------------------------------------------------------------
                            \# Table                        Responsibility
  ---------------------------- ---------------------------- -----------------------
                             1 `company_settings`           Single-company
                                                            configuration and
                                                            currency

                             2 `users`                      Employee,
                                                            administrator, manager,
                                                            and system accounts

                             3 `roles`                      Named access roles

                             4 `permissions`                Individual application
                                                            permissions

                             5 `user_roles`                 User-to-role
                                                            assignments

                             6 `role_permissions`           Role-to-permission
                                                            assignments

                             7 `products`                   Product master data and
                                                            current prices

                             8 `warehouses`                 Warehouse identity,
                                                            location, and capacity

                             9 `inventory`                  Current quantity by
                                                            product, warehouse, and
                                                            condition

                            10 `inventory_operations`       Parent record for a
                                                            business stock
                                                            operation

                            11 `inventory_transactions`     Immutable individual
                                                            stock movements

                            12 `warehouse_transfer_lines`   Explicit
                                                            source-to-destination
                                                            transfer details

                            13 `product_price_history`      Historical purchase-
                                                            and selling-price
                                                            changes
  ---------------------------------------------------------------------------------

## 3. Entity relationship diagram (ERD)

The diagram shows the principal foreign-key relationships.
`company_settings` is a singleton configuration table and is not related
to the other entities by a foreign key.

``` mermaid
erDiagram
    USERS ||--o{ USER_ROLES : assigned
    ROLES ||--o{ USER_ROLES : contains
    ROLES ||--o{ ROLE_PERMISSIONS : grants
    PERMISSIONS ||--o{ ROLE_PERMISSIONS : assigned

    PRODUCTS ||--o{ INVENTORY : stocked_as
    WAREHOUSES ||--o{ INVENTORY : holds

    USERS ||--o{ INVENTORY_OPERATIONS : creates
    INVENTORY_OPERATIONS ||--o{ INVENTORY_TRANSACTIONS : groups
    INVENTORY ||--o{ INVENTORY_TRANSACTIONS : affected_by

    INVENTORY_OPERATIONS ||--o{ WAREHOUSE_TRANSFER_LINES : includes
    INVENTORY ||--o{ WAREHOUSE_TRANSFER_LINES : source_balance
    INVENTORY ||--o{ WAREHOUSE_TRANSFER_LINES : destination_balance
    WAREHOUSE_TRANSFER_LINES ||--o{ INVENTORY_TRANSACTIONS : generates

    INVENTORY_TRANSACTIONS ||--o{ INVENTORY_TRANSACTIONS : corrects_or_references

    PRODUCTS ||--o{ PRODUCT_PRICE_HISTORY : has_history
    USERS ||--o{ PRODUCT_PRICE_HISTORY : changes

    USERS ||--o{ INVENTORY_TRANSACTIONS : exception_authoriser
    INVENTORY_TRANSACTIONS ||--o| INVENTORY_TRANSACTION_OVERRIDES : has_override_audit
    USERS ||--o{ INVENTORY_TRANSACTION_OVERRIDES : authorises
```

**Relationship notes:**

-   A user can have multiple roles; a role can be assigned to multiple
    users.
-   A role can have multiple permissions; a permission can belong to
    multiple roles.
-   A product can have many inventory balances, and a warehouse can hold
    many inventory balances.
-   Each inventory balance is for exactly one product, one warehouse,
    and one stock condition.
-   One operation can group many inventory transactions and many
    transfer lines.
-   Each inventory transaction changes exactly one inventory balance.
-   A transfer line identifies a source balance, a destination balance,
    and a quantity. It is expected to generate exactly two transaction
    rows: one source leg and one destination leg.
-   A transaction can reference an earlier transaction for a return or
    correction.
-   Price-history rows identify the product and the user who changed the
    price.
-   Each inventory transaction can have zero or one override-audit row.
    An audit row records a price override, a transaction-time override,
    or both, and identifies the authorising user.

## 4. Table specifications

### 4.1 `company_settings`

**Purpose:** Stores company-wide configuration. V1 supports one company
per deployment.

  -----------------------------------------------------------------------
  Column                  Type                    Rules / meaning
  ----------------------- ----------------------- -----------------------
  `id`                    `SMALLINT`              Primary key;
                                                  constrained to `1`

  `company_name`          `VARCHAR(200)`          Required

  `currency_code`         `CHAR(3)`               Required; uppercase
                                                  three-letter currency
                                                  code

  `created_at`            `TIMESTAMPTZ`           Required; defaults to
                                                  current database
                                                  transaction time

  `updated_at`            `TIMESTAMPTZ`           Required; updated by
                                                  application or trigger
  -----------------------------------------------------------------------

**Constraints and implementation:** - `CHECK (id = 1)` ensures that no
second settings row can be inserted with another ID. The seed/migration
process inserts the one configuration row. - Validate that
`currency_code` is a supported ISO 4217 code in application logic; a
three-letter format check alone does not prove that a code is valid. -
Currency is company-wide in V1; individual transaction rows do not
repeat the currency code. - `updated_at` needs explicit application or
trigger handling; a default only applies on insert.

### 4.2 `users`

**Purpose:** Stores human users and the designated system account used
for automated operations.

  -----------------------------------------------------------------------
  Column                  Type                    Rules / meaning
  ----------------------- ----------------------- -----------------------
  `id`                    `UUID`                  Primary key; generated
                                                  by PostgreSQL

  `name`                  `VARCHAR(150)`          Required

  `email`                 `VARCHAR(255)`          Required;
                                                  case-insensitive unique
                                                  index

  `password_hash`         `TEXT`                  Required; secure
                                                  password hash only

  `is_active`             `BOOLEAN`               Required; defaults to
                                                  `TRUE`

  `is_system`             `BOOLEAN`               Required; defaults to
                                                  `FALSE`; identifies the
                                                  non-human system
                                                  account

  `created_at`            `TIMESTAMPTZ`           Required; defaults to
                                                  current database
                                                  transaction time

  `updated_at`            `TIMESTAMPTZ`           Required; updated by
                                                  application or trigger
  -----------------------------------------------------------------------

**Constraints and implementation:** - Unique index on `LOWER(email)`
prevents case-variant duplicate accounts. - Store only a secure password
hash, such as Argon2id output; never store plaintext passwords. -
Deactivate users instead of deleting users with historical activity. -
The system account must not authenticate through normal employee login.
Restrict creation and modification of `is_system` through privileged
application/database paths; do not rely on the boolean alone as a
security boundary. - Human operations and automated operations both have
a non-null `created_by` reference through the designated user record.

### 4.3 `roles`

**Purpose:** Defines named access roles, such as Admin, Manager, and
Employee.

  Column          Type            Rules / meaning
  --------------- --------------- -------------------------------------
  `id`            `UUID`          Primary key
  `name`          `VARCHAR(50)`   Required, unique
  `description`   `TEXT`          Optional
  `created_at`    `TIMESTAMPTZ`   Required; default current timestamp

Role names are useful for administration and display. Application
authorisation must check permissions rather than relying on role-name
comparisons.

### 4.4 `permissions`

**Purpose:** Defines individual actions that can be granted to roles.

  -----------------------------------------------------------------------
  Column                  Type                    Rules / meaning
  ----------------------- ----------------------- -----------------------
  `id`                    `UUID`                  Primary key

  `code`                  `VARCHAR(100)`          Required, unique,
                                                  stable permission
                                                  identifier

  `description`           `TEXT`                  Optional

  `created_at`            `TIMESTAMPTZ`           Required; default
                                                  current timestamp
  -----------------------------------------------------------------------

Initial permission catalogue:

  Permission             Intended action
  ---------------------- -------------------------------------------
  `product.create`       Create products
  `product.view`         View products
  `product.update`       Update product details
  `product.archive`      Archive products
  `warehouse.create`     Create warehouses
  `warehouse.view`       View warehouses
  `warehouse.update`     Update warehouse details
  `inventory.view`       View stock balances
  `inventory.adjust`     Perform stock adjustments
  `inventory.transfer`   Transfer stock between warehouses
  `inventory.correct`    Authorise corrective inventory operations
  `inventory.operate`    Perform permitted normal stock operations
  `user.manage`          Manage user accounts
  `role.manage`          Manage roles and permission assignments

Permission codes should be treated as stable identifiers. Seed roles and
their permission assignments through migrations or seed scripts.

### 4.5 `user_roles`

**Purpose:** Many-to-many association between users and roles.

  -----------------------------------------------------------------------
  Column                  Type                    Rules / meaning
  ----------------------- ----------------------- -----------------------
  `user_id`               `UUID`                  Required; FK to
                                                  `users.id`

  `role_id`               `UUID`                  Required; FK to
                                                  `roles.id`

  `assigned_at`           `TIMESTAMPTZ`           Required; defaults to
                                                  current timestamp
  -----------------------------------------------------------------------

**Primary key:** `(user_id, role_id)`.

-   Prevents assigning the same role to the same user twice.
-   `ON DELETE CASCADE` on `user_id` is acceptable only for legitimate
    pre-history user deletion; operational users should be deactivated.
-   `ON DELETE RESTRICT` on `role_id` prevents deleting an assigned
    role.
-   Add an index on `role_id` for reverse lookups.

### 4.6 `role_permissions`

**Purpose:** Many-to-many association between roles and permissions.

  -----------------------------------------------------------------------
  Column                  Type                    Rules / meaning
  ----------------------- ----------------------- -----------------------
  `role_id`               `UUID`                  Required; FK to
                                                  `roles.id`

  `permission_id`         `UUID`                  Required; FK to
                                                  `permissions.id`

  `assigned_at`           `TIMESTAMPTZ`           Required; defaults to
                                                  current timestamp
  -----------------------------------------------------------------------

**Primary key:** `(role_id, permission_id)`.

-   Prevents duplicate role-permission assignments.
-   `ON DELETE CASCADE` on `role_id` removes associations when an unused
    role is deleted.
-   `ON DELETE RESTRICT` on `permission_id` prevents deleting a
    permission still assigned to a role.
-   Add an index on `permission_id` for reverse lookups.
-   A user's effective permissions are the union of permissions from all
    assigned roles.

### 4.7 `products`

**Purpose:** Stores product master data, current prices, movement
controls, lifecycle status, and storage requirement.

  ------------------------------------------------------------------------------
  Column                         Type                    Rules / meaning
  ------------------------------ ----------------------- -----------------------
  `id`                           `UUID`                  Primary key; generated

  `sku`                          `VARCHAR(100)`          Required;
                                                         case-insensitive unique
                                                         index; may change

  `name`                         `VARCHAR(200)`          Required; product names
                                                         need not be unique

  `description`                  `TEXT`                  Optional

  `purchase_price`               `NUMERIC(14,2)`         Required; default `0`;
                                                         non-negative

  `selling_price`                `NUMERIC(14,2)`         Required; default `0`;
                                                         non-negative

  `unit`                         `VARCHAR(30)`           Required; e.g. `pcs`,
                                                         `kg`, `litre`, `box`,
                                                         `metre`

  `allows_fractional_quantity`   `BOOLEAN`               Required; default
                                                         `FALSE`

  `storage_per_unit`             `NUMERIC(12,6)`         Required; default `0`;
                                                         non-negative

  `allow_incoming`               `BOOLEAN`               Required; default
                                                         `TRUE`

  `allow_outgoing`               `BOOLEAN`               Required; default
                                                         `TRUE`

  `status`                       `VARCHAR(20)`           Required; one of
                                                         `active`,
                                                         `discontinued`,
                                                         `archived`

  `created_at`                   `TIMESTAMPTZ`           Required; default
                                                         current timestamp

  `updated_at`                   `TIMESTAMPTZ`           Required; updated by
                                                         application or trigger
  ------------------------------------------------------------------------------

**Important rules:** - `id` is the stable internal identity; SKU is a
changeable business identifier. - Enforce SKU uniqueness using a unique
index on `LOWER(sku)`. - Product names may be duplicated. - Product
current prices are stored here; price changes are separately recorded in
`product_price_history`. - `allows_fractional_quantity` is enforced by
application logic when accepting quantity changes. - `allow_incoming`
and `allow_outgoing` are independent controls, not lifecycle states. -
`active`: normal operations subject to the movement controls. -
`discontinued`: block new supplier purchases; remaining eligible
saleable stock may still be sold. - `archived`: block normal stock
operations but retain balances and history. Exceptional actions require
an authorised reactivation or controlled administrative process. -
Changing `storage_per_unit` affects all existing stock immediately.
Recalculate occupancy in every affected warehouse, reject the change if
any capacity would be exceeded, and commit atomically.

### 4.8 `warehouses`

**Purpose:** Stores warehouse identity, location, capacity, and
activation state.

  -----------------------------------------------------------------------
  Column                  Type                    Rules / meaning
  ----------------------- ----------------------- -----------------------
  `id`                    `UUID`                  Primary key; generated

  `code`                  `VARCHAR(50)`           Required, unique,
                                                  changeable business
                                                  identifier

  `name`                  `VARCHAR(200)`          Required

  `location`              `TEXT`                  Required

  `max_capacity`          `BIGINT`                Required; non-negative
                                                  whole storage positions

  `is_active`             `BOOLEAN`               Required; defaults to
                                                  `TRUE`

  `created_at`            `TIMESTAMPTZ`           Required; default
                                                  current timestamp

  `updated_at`            `TIMESTAMPTZ`           Required; updated by
                                                  application or trigger
  -----------------------------------------------------------------------

**Important rules:** - Foreign keys reference `id`, not the warehouse
code. - Capacity is measured in whole storage positions. - A capacity
reduction is rejected if it would fall below current occupied
capacity. - A warehouse can be deactivated only after stock is cleared
across all conditions. - Inactive warehouses cannot participate in
normal stock operations. - Capacity validation must be concurrency-safe.

### 4.9 `inventory`

**Purpose:** Stores current stock balances only. It is not the
transaction ledger.

  -----------------------------------------------------------------------
  Column                  Type                    Rules / meaning
  ----------------------- ----------------------- -----------------------
  `id`                    `UUID`                  Primary key; generated

  `product_id`            `UUID`                  Required; FK to
                                                  `products.id`

  `warehouse_id`          `UUID`                  Required; FK to
                                                  `warehouses.id`

  `condition`             `VARCHAR(30)`           Required; one of
                                                  `saleable`,
                                                  `inspection`,
                                                  `damaged`, `expired`

  `quantity`              `NUMERIC(20,6)`         Required; default `0`;
                                                  non-negative

  `created_at`            `TIMESTAMPTZ`           Required; default
                                                  current timestamp

  `updated_at`            `TIMESTAMPTZ`           Required; updated by
                                                  application or trigger
  -----------------------------------------------------------------------

**Unique constraint:** `(product_id, warehouse_id, condition)`.

**Important rules:** - One row represents one product in one warehouse
under one stock condition. - Zero-quantity rows are retained; do not
delete them when stock reaches zero. - Quantity uses exact decimal
arithmetic. - Negative balances are prohibited by a database CHECK
constraint. - Fractional-quantity policy is enforced by the
application. - Product measurement quantity and warehouse storage
occupancy are different concepts. - Inventory balance changes and
corresponding ledger inserts must happen atomically. - Approved
condition transitions are enforced by the inventory service, not by a
simple row CHECK.

**Occupancy calculation:**

For each product in each warehouse, aggregate quantity across all
conditions first:

`product_occupancy = CEIL(total_quantity_across_conditions * storage_per_unit)`

Then sum each product's rounded occupancy to obtain warehouse occupancy.
Do **not** apply `CEIL` separately to each condition.

`available_capacity = max_capacity - occupied_capacity`.

### 4.10 `inventory_operations`

**Purpose:** Parent/header record for an overall business event. One
operation can affect multiple products and warehouses.

  Column             Type            Rules / meaning
  ------------------ --------------- -------------------------------------
  `id`               `UUID`          Primary key; generated
  `operation_type`   `VARCHAR(40)`   Required; controlled set below
  `created_by`       `UUID`          Required; FK to `users.id`
  `reason`           `TEXT`          Required; must not be blank
  `created_at`       `TIMESTAMPTZ`   Required; default current timestamp

Allowed operation types:

-   `opening_stock`
-   `purchase_receipt`
-   `sale_dispatch`
-   `customer_return`
-   `warehouse_transfer`
-   `stock_adjustment`
-   `condition_change`
-   `write_off`
-   `promotional_issue`

**Important rules:** - `created_by` is always populated, including
automated operations (use the designated system account). - Reason is
mandatory. - No completion-status column is used. The operation and all
effects are committed atomically; failures roll back. - Operations are
immutable after creation. - Operation timestamp and individual
transaction timestamps are distinct. - Index operation history by
creation time and by `(created_by, created_at)`.

### 4.11 `inventory_transactions`

**Purpose:** Immutable ledger of individual stock movements. Each
transaction changes exactly one inventory balance.

  -----------------------------------------------------------------------------------
  Column                      Type                    Rules / meaning
  --------------------------- ----------------------- -------------------------------
  `id`                        `UUID`                  Primary key; generated

  `operation_id`              `UUID`                  Required; FK to
                                                      `inventory_operations.id`

  `inventory_id`              `UUID`                  Required; FK to `inventory.id`

  `quantity_change`           `NUMERIC(20,6)`         Required; non-zero, signed

  `unit_price`                `NUMERIC(14,4)`         Optional; non-negative when
                                                      present

  `original_transaction_id`   `UUID`                  Optional self-FK to
                                                      `inventory_transactions.id`

  `transfer_line_id`          `UUID`                  Optional FK to
                                                      `warehouse_transfer_lines.id`

  `transfer_leg`              `VARCHAR(15)`           Optional; `source` or
                                                      `destination`

  `exception_authorized_by`   `UUID`                  Optional FK to `users.id`

  `exception_reason`          `TEXT`                  Optional; required with
                                                      authoriser

  `transaction_at`            `TIMESTAMPTZ`           Required; defaults to
                                                      `CURRENT_TIMESTAMP`; authorised
                                                      custom value may be supplied
  -----------------------------------------------------------------------------------

**Important rules:** - Positive `quantity_change` increases a balance;
negative decreases it. - `quantity_change` cannot be zero. - One
`unit_price` column is sufficient: for `purchase_receipt` it means
purchase price; for `sale_dispatch` it means selling price. Other
operation types use `NULL`. - Purchase and sale price requirements are
cross-table/business rules and must be checked in the service. -
Transaction prices use `NUMERIC(14,4)`; current product prices use
`NUMERIC(14,2)`. - `transaction_at` is the business-effective time of the individual
movement. PostgreSQL supplies `CURRENT_TIMESTAMP` by default; this is
the start time of the current database transaction. A privileged,
audited workflow may supply a custom timestamp. - `recorded_at` is the
database-recorded time and defaults to `clock_timestamp()`, which reads
the actual wall-clock time when the default is evaluated. It is separate
from the business-effective `transaction_at`. -
`original_transaction_id` supports returns and corrections. If the
original cannot be identified, require an authorised exception and
reason. - Corrections create new operations and transactions; historical
rows are not edited or deleted. - Transfer transactions reference a
transfer line and identify the `source` or `destination` leg. - A unique
constraint on `(transfer_line_id, transfer_leg)` prevents duplicate legs
for one transfer line. PostgreSQL permits multiple NULL values in this
ordinary unique constraint. - The application must guarantee that each
transfer line produces exactly two matching transactions.

### 4.12 `inventory_transaction_overrides`

**Purpose:** Stores an immutable audit record when a transaction's unit price,
business-effective timestamp, or both are explicitly overridden during creation.

| Column | Type | Rules / meaning |
|---|---|---|
| `id` | `UUID` | Primary key; generated |
| `transaction_id` | `UUID` | Required; unique FK to `inventory_transactions.id` |
| `original_unit_price` | `NUMERIC(14,4)` | Original default price; paired with overridden price |
| `overridden_unit_price` | `NUMERIC(14,4)` | Actual overridden price; non-negative |
| `price_override_reason` | `TEXT` | Required and non-blank when price is overridden |
| `original_transaction_at` | `TIMESTAMPTZ` | Original business-effective timestamp |
| `overridden_transaction_at` | `TIMESTAMPTZ` | Actual overridden business-effective timestamp |
| `timestamp_override_reason` | `TEXT` | Required and non-blank when timestamp is overridden |
| `authorized_by` | `UUID` | Required; FK to `users.id` |
| `created_at` | `TIMESTAMPTZ` | Required; defaults to `clock_timestamp()` |

**Constraints and implementation:**

- `UNIQUE(transaction_id)` enforces at most one override-audit row per
  transaction. A transaction with no overrides has no row.
- The price fields must be either both NULL or both present. When present,
  both values must be non-negative and different, and the reason must be
  non-blank.
- The timestamp fields must be either both NULL or both present. When
  present, the values must differ and the reason must be non-blank.
- At least one override pair must be present; empty audit rows are rejected.
- `authorized_by` identifies the user who authorised/performed the override.
  The V1 policy is Manager or Admin for price overrides and Admin only for
  timestamp overrides. If both are overridden, Admin authorisation is required.
- The application obtains the original default price from the product and
  stores the actual selected price in `inventory_transactions.unit_price`.
  The audit row stores both values.
- For timestamp overrides, the service must capture the original default
  business timestamp accurately and persist the same value in the transaction
  and audit row. `recorded_at` remains independently database-generated.
- The transaction and its override-audit row must be inserted in the same
  database transaction. If either insert fails, both must roll back.
- An override is supplied only when creating a transaction. Historical
  transactions and their override records are not edited later; corrections
  are new business records.

### 4.13 `warehouse_transfer_lines`

**Purpose:** Explicitly represents one product/condition quantity moving
from one inventory balance to another.

  Column                       Type              Rules / meaning
  ---------------------------- ----------------- -------------------------------------------
  `id`                         `UUID`            Primary key; generated
  `operation_id`               `UUID`            Required; FK to `inventory_operations.id`
  `source_inventory_id`        `UUID`            Required; FK to `inventory.id`
  `destination_inventory_id`   `UUID`            Required; FK to `inventory.id`
  `quantity`                   `NUMERIC(20,6)`   Required; strictly positive
  `created_at`                 `TIMESTAMPTZ`     Required; default current timestamp

**Important rules:** - Source and destination inventory IDs must
differ. - Both balances must belong to the same product and stock
condition, but different warehouses. - Source quantity must be
sufficient. - Destination warehouse capacity must be sufficient. -
Partial transfers are supported when the employee explicitly requests a
quantity not exceeding available stock. - Each transfer line generates
exactly two transactions: source `-quantity`, destination `+quantity`. -
Both transaction rows, the transfer line, and both balance updates are
committed atomically. - Service logic must validate matching
products/conditions, warehouse activity, quantity equality, and both
legs. - Lock affected rows/warehouses in a deterministic order to reduce
deadlocks and prevent concurrent overdraw/over-capacity.

### 4.14 `product_price_history`

**Purpose:** Records every change to a product's purchase or selling
price.

  -----------------------------------------------------------------------
  Column                  Type                    Rules / meaning
  ----------------------- ----------------------- -----------------------
  `id`                    `UUID`                  Primary key; generated

  `product_id`            `UUID`                  Required; FK to
                                                  `products.id`

  `price_type`            `VARCHAR(20)`           Required; `purchase` or
                                                  `selling`

  `old_price`             `NUMERIC(14,2)`         Required; non-negative

  `new_price`             `NUMERIC(14,2)`         Required; non-negative
                                                  and different from old
                                                  price

  `changed_by`            `UUID`                  Required; FK to
                                                  `users.id`

  `changed_at`            `TIMESTAMPTZ`           Required; default
                                                  current timestamp
  -----------------------------------------------------------------------

**Important rules:** - Changing purchase and selling prices creates two
separate history rows. - Current product price update and history
insertion occur in the same database transaction. - Price-history rows
are immutable. - Index by `(product_id, changed_at)` for product
price-history queries.

------------------------------------------------------------------------

## 5. Key business rules and where they are enforced

A major schema-design distinction is that not every business rule can be
enforced by a row-level SQL CHECK constraint.

  -------------------------------------------------------------------------
  Rule                                  Primary enforcement
  ------------------------------------- -----------------------------------
  UUID identity and foreign-key         PostgreSQL
  existence                             

  SKU uniqueness ignoring case          PostgreSQL unique expression index

  Email uniqueness ignoring case        PostgreSQL unique expression index

  One inventory row per                 PostgreSQL unique constraint
  product/warehouse/condition           

  Non-negative inventory balance        PostgreSQL CHECK plus service logic

  Non-zero signed transaction quantity  PostgreSQL CHECK

  Non-negative prices                   PostgreSQL CHECK

  Valid operation-type and stock-effect Inventory service
  combinations                          

  Purchase/sale unit-price requirement  Inventory service

  Product fractional-quantity policy    Inventory service

  Product lifecycle and                 Inventory service
  incoming/outgoing restrictions        

  Valid stock-condition transitions     Inventory service

  Return quantity does not exceed       Inventory service, with concurrency
  returnable quantity                   protection

  Corrective operation permissions and  Permission layer + inventory
  references                            service

  Exactly two matching transfer         Inventory service inside one DB
  transactions                          transaction

  Transfer source/destination product   Inventory service
  and condition match                   

  Warehouse capacity calculations       Inventory service

  Product storage requirement change    Inventory service, atomically
  across all affected warehouses        

  Warehouse capacity reduction          Inventory service, atomically
  validation                            

  User and role permission checks       Authorisation layer

  Transaction/operation/price-history   Database privileges and/or
  immutability                          triggers, plus application policy

  Current balance equals sum of ledger  Reconciliation process/test
  effects                               
  -------------------------------------------------------------------------

## 6. Important operation flows

### 6.1 Purchase receipt

1.  Validate user permission, product status, and `allow_incoming`.
2.  Validate product quantity rules and purchase price.
3.  Lock the affected inventory/warehouse resources.
4.  Create one `inventory_operations` row.
5.  Create the positive `inventory_transactions` row(s) with purchase
    `unit_price`.
6.  Update current `inventory` balances.
7.  Commit all changes together.

### 6.2 Sale dispatch

1.  Validate permission, product status, and `allow_outgoing`.
2.  Confirm sufficient saleable stock.
3.  Validate selling price and quantity.
4.  Lock affected balances/warehouse resources.
5.  Create operation and negative transaction rows with selling
    `unit_price`.
6.  Update current balances.
7.  Commit atomically.

### 6.3 Warehouse transfer

1.  Validate transfer permission and both warehouses are active.
2.  Validate source and destination balances refer to the same product
    and condition.
3.  Validate source quantity and destination capacity.
4.  Create one operation and a transfer line for each product movement.
5.  Create exactly two transaction rows per transfer line: source
    negative and destination positive.
6.  Update both balances.
7.  Commit atomically; otherwise roll back everything.

### 6.4 Customer return

1.  Link the return to the original sale transaction whenever
    identifiable.
2.  Check remaining returnable quantity.
3.  If the original sale cannot be identified, require an authorised
    exception and reason.
4.  Returned stock enters `inspection` condition first.
5.  Record the return as a new operation and transaction; never edit the
    original sale.

### 6.5 Stock adjustment

1.  Require the `inventory.adjust` permission.
2.  Require a meaningful reason and responsible actor.
3.  Create a new adjustment operation and signed transaction.
4.  Update the current balance atomically.
5.  Preserve the adjustment in the immutable ledger.

### 6.6 Correcting a historical transaction

1.  Require the `inventory.correct` permission; the current policy
    reserves correction authorisation to Admin.
2.  Do not edit or delete the incorrect historical transaction.
3.  Create a corrective operation with a reason and a reference to the
    original transaction.
4.  Record the reversing/correcting stock movement as new transaction
    rows.
5.  Record the correct movement separately when appropriate.
6.  Commit all correction effects atomically.

## 7. Stock conditions and transitions

The four stock conditions are:

-   `saleable`
-   `inspection`
-   `damaged`
-   `expired`

The current proposed allowed transition matrix is:

  From           Allowed destinations
  -------------- ------------------------------------
  `saleable`     `inspection`, `damaged`, `expired`
  `inspection`   `saleable`, `damaged`, `expired`
  `damaged`      `inspection`, `expired`
  `expired`      `inspection`, `damaged`

These transitions should be validated by the inventory service. A
condition change is represented as a decrease from the source-condition
balance and an equal increase in the destination-condition balance under
one operation.

## 8. Capacity calculation

Capacity is measured in whole storage positions.

For each product in each warehouse:

1.  Sum the product's quantity across all conditions.
2.  Multiply by the product's `storage_per_unit`.
3.  Apply `CEIL` once to that product's aggregate occupancy.
4.  Sum the rounded occupancy for all products in the warehouse.

Formula:

`warehouse_occupied_capacity = SUM(CEIL(product_total_quantity * product.storage_per_unit))`

`warehouse_available_capacity = max_capacity - warehouse_occupied_capacity`

Do not round each condition separately. Capacity-affecting operations
must use a consistent locking strategy so two concurrent operations
cannot both consume the same remaining capacity.

## 9. Index plan

Primary keys and UNIQUE constraints create indexes automatically. Do not
create duplicate indexes for those same key columns without a measured
query need.

Proposed additional indexes:

  ---------------------------------------------------------------------------------------
  Table                        Index                              Purpose
  ---------------------------- ---------------------------------- -----------------------
  `users`                      Unique `LOWER(email)`              Case-insensitive email
                                                                  uniqueness and lookup

  `products`                   Unique `LOWER(sku)`                Case-insensitive SKU
                                                                  uniqueness and lookup

  `user_roles`                 `(role_id)`                        Find users assigned to
                                                                  a role

  `role_permissions`           `(permission_id)`                  Find roles granting a
                                                                  permission

  `inventory`                  `(warehouse_id, condition)`        Warehouse
                                                                  stock/condition queries

  `inventory_operations`       `(created_by, created_at)`         User operation history

  `inventory_operations`       `(created_at)`                     Time-based operation
                                                                  history

  `inventory_transactions`     `(operation_id)`                   Retrieve all movements
                                                                  in an operation

  `inventory_transactions`     `(inventory_id, transaction_at)`   Inventory movement
                                                                  history

  `inventory_transactions`     `(original_transaction_id)`        Find
                                                                  returns/corrections
                                                                  referencing a
                                                                  transaction

  `warehouse_transfer_lines`   `(operation_id)`                   Retrieve transfer lines
                                                                  for an operation

  `product_price_history`      `(product_id, changed_at)`         Product price history
  ---------------------------------------------------------------------------------------

The unique constraint on
`inventory(product_id, warehouse_id, condition)` already creates a
B-tree index whose leading columns are `product_id, warehouse_id`. Add
other inventory indexes only after reviewing actual query patterns and
query plans.

## 10. Foreign-key deletion policy

Core business and audit records should not be hard-deleted after use.

-   `inventory` references products and warehouses with
    `ON DELETE RESTRICT`.
-   `inventory_operations` references users with `ON DELETE RESTRICT`.
-   `inventory_transactions` references operations and inventory with
    `ON DELETE RESTRICT`.
-   Transfer lines reference operations and inventory balances with
    `ON DELETE RESTRICT`.
-   Price history references products and users with
    `ON DELETE RESTRICT`.
-   Users and warehouses are deactivated instead of deleted after use.
-   Products are discontinued or archived instead of deleted after use.
-   Cascades are limited to association rows such as `user_roles` and
    `role_permissions`, and should not be used to erase operational
    history.

## 11. Concurrency and transaction integrity

All stock-changing workflows must use one consistent concurrency
strategy.

Recommended V1 approach:

1.  Start a PostgreSQL transaction.
2.  Determine all affected warehouses and inventory rows.
3.  Lock affected resources in a deterministic order (for example, sort
    UUIDs before acquiring locks).
4.  Read the latest balances and capacity-relevant values after
    acquiring locks.
5.  Validate stock availability, product rules, warehouse status, and
    capacity.
6.  Insert operation, transaction, transfer, or history records.
7.  Update current inventory balances.
8.  Commit.
9.  Roll back all changes if any validation or write fails.

A row-level lock on an inventory row cannot by itself protect a
warehouse capacity aggregate when a relevant inventory row does not yet
exist. The implementation must also lock a stable warehouse row (or use
another carefully designed serialisation mechanism) for
capacity-affecting operations.

The same locking protocol must be followed by: - Purchases and
receipts - Sales and dispatches - Transfers - Returns - Adjustments -
Condition changes - Product storage requirement changes - Warehouse
capacity changes

## 12. Database implementation and validation status

The schema was installed in PostgreSQL 16 on port `5434` in the
`inventory_management` database using the `inventory_app` role. The
schema-upgrade migration added `recorded_at`, created
`inventory_transaction_overrides`, and installed immutable-history triggers.

### 12.1 Structural verification completed

The verification queries returned the expected results:

| Verification | Expected | Result |
|---|---:|---|
| Tables in `public` | 14 | Passed |
| Foreign keys | 19 | Passed |
| Immutable trigger event entries | 4 | Passed |
| `inventory_transactions.recorded_at` | `TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp()` | Passed |
| `inventory_transactions.transaction_at` | `TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP` | Passed |

The four trigger event entries are the `BEFORE UPDATE` and `BEFORE DELETE`
triggers on each of `inventory_transactions` and
`inventory_transaction_overrides`.

The foreign-key verification includes both new override-table references:
`transaction_id -> inventory_transactions.id` and
`authorized_by -> users.id`.

These checks establish that the expected database objects exist and are
configured as inspected. They do not prove all application-level rules,
trigger behaviour under every privilege level, or concurrency correctness.

### 12.2 Remaining application-level validation

1. **Transfer completeness:** Verify that each transfer line produces exactly
   two matching transaction legs with equal and opposite quantities.
2. **Operation completeness:** Ensure every committed operation has at least
   one transaction.
3. **Override authorisation:** Enforce Manager/Admin price override and
   Admin-only timestamp override permissions.
4. **Override audit atomicity:** Insert the transaction and its override row
   in one database transaction; verify rollback if either write fails.
5. **Timestamp pairing:** Ensure the original timestamp written to the audit
   row exactly matches the original business timestamp used for the
   transaction.
6. **Ledger immutability:** Test that ordinary application-role UPDATE and
   DELETE attempts on transactions and override rows are rejected. A
   sufficiently privileged database owner can still alter triggers or
   privileges, so operational database access must be restricted.
7. **Opening stock:** Implement a controlled opening-stock workflow so
   initial balances are represented in the ledger.
8. **Correction model:** Test reversing and replacement movements without
   double-counting.
9. **Return tracking:** Safely calculate remaining returnable quantity under
   concurrent return requests.
10. **Price history:** Keep product price updates and history inserts atomic.
11. **Updated timestamps:** Add a consistent mechanism for `updated_at` on
    mutable tables; defaults do not automatically change values on UPDATE.
12. **Permission catalogue:** Seed and test the initial permissions and role
    assignments.
13. **Concurrency:** Test stock, capacity, transfer, and product-storage
    changes under concurrent requests.
14. **Reconciliation:** Test that current inventory balances reconcile with
    the ledger effects.

## 13. Recommended table creation order

Because `inventory_transactions` references `warehouse_transfer_lines`,
create the tables in this order:

1.  `company_settings`
2.  `users`
3.  `roles`
4.  `permissions`
5.  `user_roles`
6.  `role_permissions`
7.  `products`
8.  `warehouses`
9.  `inventory`
10. `inventory_operations`
11. `warehouse_transfer_lines`
12. `inventory_transactions`
13. `product_price_history`
14. `inventory_transaction_overrides`

Create `inventory_transaction_overrides` after `inventory_transactions`,
because it references the transaction table. The transfer-line foreign
key can be declared directly because `warehouse_transfer_lines` is
created before `inventory_transactions`.

## 14. V1 design summary

The database separates three concepts that must not be confused:

-   **`inventory`** --- current stock balance.
-   **`inventory_operations`** --- the overall business event, including
    actor, reason, operation type, and operation timestamp.
-   **`inventory_transactions`** --- each individual stock movement,
    with its own inventory reference, signed quantity, applicable unit
    price, business-effective timestamp, and database-recorded timestamp.
-   **`inventory_transaction_overrides`** --- immutable audit details
    for authorised price and/or business-effective timestamp overrides.

This separation is central to reliable stock tracking, auditability,
transfers, corrections, and future reconciliation.

**Next engineering phase:** Commit the verified V1 schema and design
documentation, then begin the backend implementation: application
configuration, database connectivity, SQLAlchemy models, Alembic
migration management, and the first FastAPI health endpoint. Business
rules and concurrency guarantees will be validated incrementally through
service and integration tests.
