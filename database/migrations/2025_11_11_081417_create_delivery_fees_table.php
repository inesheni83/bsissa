<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    /**
     * Run the migrations.
     */
    public function up(): void
    {
        Schema::create('delivery_fees', function (Blueprint $table) {
            $table->id();
            $table->foreignId('order_id')->nullable()->constrained()->nullOnDelete();
            $table->string('delivery_person_name', 100);
            $table->string('delivery_person_phone', 20);
            $table->string('region', 120);
            $table->string('city', 120);
            $table->decimal('amount', 10, 2);
            // Compatible avec MySQL et PostgreSQL
            $table->string('status', 20)->default('pending');
            $table->date('delivery_date');
            $table->text('notes')->nullable();
            $table->timestamps();
        });

        // Ajouter une contrainte CHECK pour PostgreSQL
        if (DB::getDriverName() === 'pgsql') {
            DB::statement("ALTER TABLE delivery_fees ADD CONSTRAINT delivery_fees_status_check CHECK (status IN ('pending', 'paid', 'cancelled'))");
        }
    }

    /**
     * Reverse the migrations.
     */
    public function down(): void
    {
        Schema::dropIfExists('delivery_fees');
    }
};
