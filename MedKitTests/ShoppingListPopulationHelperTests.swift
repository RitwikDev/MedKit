import Testing
import Foundation
@testable import MedKit

@Suite
struct ShoppingListPopulationHelperTests {
    @Test
    func shouldPopulate_stockout() {
        let result = ShoppingListPopulationHelper.shouldPopulate(stockEndDate: nil, expiryDate: nil, stockQuantity: 0.0)
        #expect(result == true)
    }
    
    @Test
    func shouldPopulate_healthy() {
        let result = ShoppingListPopulationHelper.shouldPopulate(stockEndDate: .distantFuture, expiryDate: .distantFuture, stockQuantity: 10.0)
        #expect(result == false)
    }

    @Test(arguments: [
        // wasOnList, wasDue, isDue, expected
        (false, false, false, false), // Not on list, nothing due
        (false, false, true, true),   // Becomes due: added automatically
        (true, true, true, true),     // Still due: stays
        (true, true, false, false),   // Automatic reason resolved: removed
        (true, false, false, true),   // Manually added: stays
        (true, false, true, true)     // Manually added and now due: stays
    ])
    func resolveIsOnShoppingList(wasOnList: Bool, wasDue: Bool, isDue: Bool, expected: Bool) {
        let result = ShoppingListPopulationHelper.resolveIsOnShoppingList(wasOnList: wasOnList, wasDue: wasDue, isDue: isDue)
        #expect(result == expected)
    }
}
