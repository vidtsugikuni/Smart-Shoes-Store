import { FieldValue, getFirestore } from 'firebase-admin/firestore';
import { ensureFirebaseAdmin } from './firebase_verify.js';
import { DEFAULT_DELIVERY_ZONES } from './delivery_core.js';

/**
 * Firestore Admin SDK backing store for trusted delivery OTP & order quotes.
 */
export function createFirestoreDeliveryStore() {
  const app = ensureFirebaseAdmin();
  const db = getFirestore(app);

  return {
    async getOrder(orderId) {
      const snap = await db.collection('orders').doc(orderId).get();
      if (!snap.exists) return null;
      return { id: snap.id, ...snap.data() };
    },

    async getOtpRecord(orderId) {
      const snap = await db.collection('delivery_otps').doc(orderId).get();
      if (!snap.exists) return null;
      return snap.data();
    },

    async saveOtpRecord(orderId, record) {
      await db.collection('delivery_otps').doc(orderId).set(
        {
          ...record,
          updatedAt: FieldValue.serverTimestamp(),
        },
        { merge: false }
      );
    },

    async incrementOtpAttempts(orderId) {
      return db.runTransaction(async (tx) => {
        const ref = db.collection('delivery_otps').doc(orderId);
        const snap = await tx.get(ref);
        const next = Number(snap.data()?.attempts || 0) + 1;
        tx.update(ref, {
          attempts: next,
          updatedAt: FieldValue.serverTimestamp(),
        });
        return next;
      });
    },

    async completeDeliveryAtomically({
      orderId,
      driverId,
      verifiedByUid,
      verifiedByRole,
      deliveredAtIso,
      isCod,
      codAmountCollected,
      notes,
    }) {
      return db.runTransaction(async (tx) => {
        const orderRef = db.collection('orders').doc(orderId);
        const otpRef = db.collection('delivery_otps').doc(orderId);
        const deliveryRef = db.collection('deliveries').doc(orderId);
        const driverRef = driverId ? db.collection('drivers').doc(driverId) : null;

        const [orderSnap, otpSnap, deliverySnap, driverSnap] = await Promise.all([
          tx.get(orderRef),
          tx.get(otpRef),
          tx.get(deliveryRef),
          driverRef ? tx.get(driverRef) : Promise.resolve(null),
        ]);

        if (!orderSnap.exists) {
          throw new Error('Order no longer exists.');
        }
        const orderData = orderSnap.data() || {};
        if (orderData.status === 'Delivered' || orderData.deliveryStatus === 'Delivered') {
          throw new Error('Order already marked Delivered.');
        }
        if (deliverySnap.exists && deliverySnap.data()?.deliveryStatus === 'Delivered') {
          throw new Error('Delivery already completed.');
        }
        if (isCod && (orderData.codCollectedAt || Number(orderData.codCollectedAmount || 0) > 0)) {
          throw new Error('Cash On Delivery already collected for this order.');
        }
        if (!otpSnap.exists || otpSnap.data()?.used) {
          throw new Error('Delivery OTP is already used or missing.');
        }

        const prevStatus = orderData.deliveryStatus || orderData.status || 'Out for Delivery';
        const historyEntry = {
          previousStatus: prevStatus,
          newStatus: 'Delivered',
          updatedBy: verifiedByUid,
          updatedByRole: verifiedByRole,
          updatedAt: deliveredAtIso,
          notes,
        };

        const existingHistory = Array.isArray(orderData.statusHistory)
          ? orderData.statusHistory
          : [];
        const nextHistory = [...existingHistory, historyEntry];

        const orderPatch = {
          status: 'Delivered',
          deliveryStatus: 'Delivered',
          deliveredAt: FieldValue.serverTimestamp(),
          deliveredAtIso,
          deliveredByDriverId: driverId || null,
          proofOfDelivery: {
            method: 'OTP',
            verifiedAt: deliveredAtIso,
            verifiedByDriverId: driverId || verifiedByUid,
            notes,
          },
          statusHistory: nextHistory,
          updatedAt: deliveredAtIso,
        };

        if (isCod) {
          orderPatch.paymentStatus = 'Paid';
          orderPatch.codCollectedAmount = codAmountCollected;
          orderPatch.codCollectedAt = deliveredAtIso;
          orderPatch.codCollectedByDriverId = driverId || verifiedByUid;
          orderPatch.codSettled = false;
        }

        tx.update(orderRef, orderPatch);

        tx.update(otpRef, {
          used: true,
          usedAt: FieldValue.serverTimestamp(),
          verifiedByUid,
        });

        const deliveryPatch = {
          orderId,
          customerId: orderData.userId || '',
          driverId: driverId || '',
          deliveryStatus: 'Delivered',
          trackingActive: false,
          // Purge live driver GPS coordinates immediately after delivery completion for privacy.
          driverLatitude: FieldValue.delete(),
          driverLongitude: FieldValue.delete(),
          driverLocationUpdatedAt: FieldValue.delete(),
          deliveredAt: deliveredAtIso,
          proofOfDelivery: orderPatch.proofOfDelivery,
          statusHistory: nextHistory,
          updatedAt: deliveredAtIso,
          ...(isCod
            ? {
                paymentStatus: 'Paid',
                codCollectedAmount: codAmountCollected,
                codCollectedAt: deliveredAtIso,
                codCollectedByDriverId: driverId || verifiedByUid,
                codSettled: false,
              }
            : {}),
        };

        if (deliverySnap.exists) {
          tx.update(deliveryRef, deliveryPatch);
        } else {
          const {
            driverLatitude: _lat,
            driverLongitude: _lng,
            driverLocationUpdatedAt: _locAt,
            ...createSafePatch
          } = deliveryPatch;
          tx.set(deliveryRef, createSafePatch, { merge: true });
        }

        if (driverRef && driverSnap && driverSnap.exists) {
          const d = driverSnap.data() || {};
          const activeIds = Array.isArray(d.activeOrderIds)
            ? d.activeOrderIds.filter((id) => id !== orderId)
            : [];
          const completed = Number(d.completedDeliveries || 0) + 1;
          const totalCod = Number(d.totalCodCollected || 0) + (isCod ? codAmountCollected : 0);
          const unsettled = Number(d.unsettledCodAmount || 0) + (isCod ? codAmountCollected : 0);

          tx.update(driverRef, {
            activeOrderIds: activeIds,
            completedDeliveries: completed,
            totalCodCollected: Number(totalCod.toFixed(2)),
            unsettledCodAmount: Number(unsettled.toFixed(2)),
            availabilityStatus:
              activeIds.length > 0 ? 'On Delivery' : d.isOnline ? 'Available' : 'Offline',
            ...(activeIds.length === 0
              ? {
                  lastLatitude: FieldValue.delete(),
                  lastLongitude: FieldValue.delete(),
                  lastLocationAt: FieldValue.delete(),
                }
              : {}),
            updatedAt: deliveredAtIso,
          });
        }

        return { trackingStopped: true, gpsCleared: true };
      });
    },

    async resolveQuoteInputs(items = [], zoneId = 'phnom_penh') {
      const resolvedItems = [];
      for (const item of items) {
        const pid = String(item.productId || '').trim();
        const qty = Number(item.quantity || 0);
        if (!pid || !Number.isInteger(qty) || qty <= 0) {
          throw new Error('Invalid productId or quantity in quote request.');
        }
        const snap = await db.collection('products').doc(pid).get();
        if (!snap.exists || snap.data()?.active === false) {
          throw new Error(`Product "${pid}" is unavailable.`);
        }
        const stock = Number(snap.data()?.stock ?? 0);
        if (stock < qty) {
          throw new Error(`Only ${stock} unit(s) available for product "${pid}".`);
        }
        const price = Number(snap.data()?.price ?? 0);
        resolvedItems.push({ productId: pid, price, quantity: qty });
      }

      const zId = String(zoneId || 'phnom_penh').trim();
      const zoneSnap = await db.collection('delivery_zones').doc(zId).get();
      let zoneFee = DEFAULT_DELIVERY_ZONES[zId]?.fee ?? 3.0;
      let zoneName = DEFAULT_DELIVERY_ZONES[zId]?.name ?? 'Other Provinces';
      let freeThreshold = 80.0;
      if (zoneSnap.exists && zoneSnap.data()?.active !== false) {
        zoneFee = Number(zoneSnap.data()?.fee ?? zoneFee);
        zoneName = String(zoneSnap.data()?.name ?? zoneName);
        freeThreshold = Number(zoneSnap.data()?.freeShippingThreshold ?? 80.0);
      }
      return { resolvedItems, zoneId: zId, zoneName, zoneFee, freeThreshold };
    },
  };
}
