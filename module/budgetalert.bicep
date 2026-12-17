targetScope = 'subscription'

@description('Budget name, unique within this subscription.')
param azskBudgetName string = 'Azure StarterKit Budget'

@description('The total amount of cost or usage to track with the budget')
@minValue(1)
param azskBudgetAmount int = 150

@description('The time covered by a budget. Tracking of the amount will be reset based on the time grain.')
@allowed([
  'Monthly'
  'Quarterly'
  'Annually'
])
param azskTimeGrain string = 'Monthly'

@description('The start date must be first of the month in YYYY-MM-DD format. Future start date should not be more than three months. Past start date should be selected within the timegrain preiod.')
param azskBudgetStartDate string

@description('Budget end date in YYYY-MM-DD format, later than the start date.')
param azskBudgetEndDate string

@description('First actual-cost notification threshold, as an integer percentage.')
@minValue(1)
@maxValue(1000)
param azskBudgetFirstThreshold int = 80

@description('Second actual-cost notification threshold, as an integer percentage.')
@minValue(1)
@maxValue(1000)
param azskBudgetSecondThreshold int = 100

@minValue(1)
@maxValue(1000)
param azskBudgetForecastThreshold int = 100

@description('The list of email addresses to send the budget notification to when the threshold is exceeded.')
@minLength(1)
@maxLength(5)
param azskEmails string[]

// A single budget needs both Actual and Forecasted notifications; AVM exposes one threshold type per budget.
resource budget 'Microsoft.Consumption/budgets@2024-08-01' = {
  name: azskBudgetName
  properties: {
    timePeriod: {
      startDate: azskBudgetStartDate
      endDate: azskBudgetEndDate
    }
    timeGrain: azskTimeGrain
    amount: azskBudgetAmount
    category: 'Cost'
    notifications: {
      NotificationForExceededBudget1: {
        enabled: true
        operator: 'GreaterThanOrEqualTo'
        thresholdType: 'Actual'
        threshold: azskBudgetFirstThreshold
        contactEmails: azskEmails
      }
      NotificationForExceededBudget2: {
        enabled: true
        operator: 'GreaterThanOrEqualTo'
        thresholdType: 'Actual'
        threshold: azskBudgetSecondThreshold
        contactEmails: azskEmails
      }
      NotificationForForecastedBudget: {
        enabled: true
        operator: 'GreaterThanOrEqualTo'
        thresholdType: 'Forecasted'
        threshold: azskBudgetForecastThreshold
        contactEmails: azskEmails
      }
    }
  }
}
