
CREATE OR REPLACE FUNCTION prevent_transaction_history_modification()
RETURNS TRIGGER AS $$
BEGIN
    RAISE EXCEPTION
        'Historical transaction records cannot be updated or deleted.';
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_immutable_inventory_transactions
BEFORE UPDATE OR DELETE
ON inventory_transactions
FOR EACH ROW
EXECUTE FUNCTION prevent_transaction_history_modification();

CREATE TRIGGER trg_immutable_transaction_overrides
BEFORE UPDATE OR DELETE
ON inventory_transaction_overrides
FOR EACH ROW
EXECUTE FUNCTION prevent_transaction_history_modification();
